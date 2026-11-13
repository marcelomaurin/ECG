#ifndef MAURINSOFT_ECG_LCD_H
#define MAURINSOFT_ECG_LCD_H
#include <Arduino.h>
#include <stdio.h>
#include <string.h>

#ifndef ECG_LCD_ENABLED
#define ECG_LCD_ENABLED 1
#endif
// 0 = probe common PCF8574/PCF8574A backpack addresses at startup.
// Set the known address explicitly when other I2C devices share this bus.
#ifndef ECG_LCD_I2C_ADDRESS
#define ECG_LCD_I2C_ADDRESS 0
#endif

#if ECG_LCD_ENABLED
#include <Wire.h>
#include <LiquidCrystal_I2C.h>

class ECGStatusLCD {
  LiquidCrystal_I2C display;
  uint8_t address;
  bool ready, cursorReady, busError;
  char text[33];
  uint8_t position;
  uint32_t lastRefresh, lastStep;

  bool probe(uint8_t candidate) {
    Wire.clearWireTimeoutFlag();
    Wire.beginTransmission(candidate);
    const uint8_t result = Wire.endTransmission();
    if (Wire.getWireTimeoutFlag()) busError = true;
    return result == 0 && !busError;
  }

  bool checkTimeout() {
    if (!Wire.getWireTimeoutFlag()) return true;
    ready = false;
    busError = true;
    return false;
  }

public:
  ECGStatusLCD() : display(0x27, 16, 2), address(0), ready(false),
    cursorReady(false), busError(false), position(32),
    lastRefresh(0), lastStep(0) { }

  // LCD initialization includes the library's power-up delays. Run it only
  // before starting Timer1/ADC, never in the acquisition loop or an ISR.
  void begin() {
    Wire.begin();
    Wire.setClock(100000UL);
    Wire.setWireTimeout(2500UL, true);
    const uint8_t configuredAddress = (uint8_t)ECG_LCD_I2C_ADDRESS;
    if (configuredAddress != 0) {
      if (probe(configuredAddress)) address = configuredAddress;
    } else {
      if (probe(0x27)) address = 0x27;
      else if (!busError && probe(0x3F)) address = 0x3F;
      for (uint8_t candidate = 0x20; !address && !busError && candidate <= 0x3F; ++candidate) {
        if ((candidate <= 0x27 || candidate >= 0x38) &&
            candidate != 0x27 && candidate != 0x3F && probe(candidate))
          address = candidate;
      }
    }
    if (!address || busError) return;
    LiquidCrystal_I2C detectedDisplay(address, 16, 2);
    detectedDisplay.init();
    if (!checkTimeout()) return;
    display = detectedDisplay; // Copy only after all library state is initialized.
    display.backlight();
    if (!checkTimeout()) return;
    ready = true;
    lastRefresh = millis() - 500UL; // First screen can start immediately.
  }

  // Called with the existing periodic protocol header. All diagnostic lines
  // start with '#', so desktop acquisition never counts them as ADC samples.
  void report() {
    if (ready) {
      Serial.print(F("#LCD,STATUS=ADAPTER_FOUND,ADDRESS=0x"));
      Serial.println(address, HEX);
    } else if (busError) {
      Serial.println(F("#LCD,STATUS=I2C_ERROR"));
    } else {
      Serial.println(F("#LCD,STATUS=NOT_FOUND"));
    }
  }

  // At most one LCD command/character per call, spaced by >=4 ms. A slow or
  // disconnected display must not monopolize the 63-frame acquisition queue.
  void update(uint32_t now, uint16_t adc, uint8_t leadOff, bool mayWrite) {
    if (!ready || !mayWrite || now-lastStep < 4UL) return;
    if (position >= 32) {
      if (now-lastRefresh < 500UL) return;
      lastStep = now;
      if (!probe(address)) {
        ready = false;
        busError = true;
        return;
      }
      strcpy(text, "ECG 500Hz       ");
      snprintf(text+16, 17, "ADC:%4u LO:%u   ", adc, (unsigned int)leadOff);
      position = 0;
      cursorReady = false;
      lastRefresh = now;
      return;
    }
    lastStep = now;
    if ((position == 0 || position == 16) && !cursorReady) {
      display.setCursor(0, position/16);
      cursorReady = true;
    } else {
      display.write((uint8_t)text[position++]);
      if (position == 16) cursorReady = false;
    }
    checkTimeout();
  }
};
#else
class ECGStatusLCD {
public:
  void begin() { }
  void report() { Serial.println(F("#LCD,STATUS=DISABLED")); }
  void update(uint32_t, uint16_t, uint8_t, bool) { }
};
#endif

#endif
