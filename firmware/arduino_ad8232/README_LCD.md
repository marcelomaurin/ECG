# LCD 16x2 I2C — ECG Nano

O firmware anterior nao inicializava LCD. O novo `arduino_ad8232.ino` usa `ecglcd.h` e a biblioteca `LiquidCrystal_I2C` para exibir a taxa nominal, ADC e estado de eletrodo solto.

No Nano classico: **SDA=A4, SCL=A5, GND=GND**. Ligue VCC a 5 V somente em modulo LCD especificado para 5 V. O AD8232 permanece em 3,3 V.

Abra `arduino_ad8232.ino` na Arduino IDE e mantenha `ecglcd.h` na mesma pasta. Selecione Arduino Nano / ATmega328P; clones antigos podem exigir a opcao Old Bootloader. A biblioteca LiquidCrystal_I2C 2.0.0 ja esta instalada neste computador. Envie para COM5 com o ECGMonitor e o Monitor Serial fechados.

O endereco e procurado automaticamente nas faixas PCF8574/PCF8574A, dando prioridade a 0x27/0x3F. O monitor serial em **115200** informa `#LCD,STATUS=ADAPTER_FOUND,ADDRESS=0x27`, `NOT_FOUND` ou `I2C_ERROR`. Responder no I2C confirma o adaptador, sem garantir compatibilidade de todo backpack. Quando o adaptador responde e o texto nao aparece, confira o contraste e o mapeamento do modulo.

O HEX `arduino_ad8232.hex` e somente a aplicacao, sem bootloader. Compilacao para Nano ATmega328P/16 MHz: 8058 bytes de programa e 1028 bytes estaticos de RAM. Aquisicao preservada em 500 Hz, protocolo v3 / 115200.

Os testes simulados cobrem enderecos, falhas, desconexao, atualizacao gradual, fila ocupada e rollover de tempo. A exibicao fisica e a taxa real da placa ainda exigem verificacao apos o envio.

[Pinos I2C oficiais do Arduino](https://github.com/arduino/reference-en/blob/master/Language/Functions/Communication/Wire.adoc) · [Biblioteca usada](https://github.com/markub3327/LiquidCrystal_I2C)
