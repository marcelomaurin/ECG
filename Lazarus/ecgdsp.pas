unit ecgdsp;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Math,
  soundfilters, numps, ecgtypes, ecgfilters;

type
  { TECGProcessor }
  TECGProcessor = class
  private
    FHighPass: TECGBiquad;
    FLowPass: TECGBiquad;
    FNotch: TECGBiquad;
    FEnableNotch: Boolean;
    FHaveSample, FSignalValid: Boolean;
    FOffset, FEnvelope: Double;
    FLastSampleMs, FSettleUntil: Int64;
    FClippedSamples: Integer;
    FSignalIssue: String;
    FBpmAverager: TAverageFilter;
    FNumPS: TNumPS;

    FEnableHighPass: Boolean;
    FEnableLowPass: Boolean;
    FEnableBpmAverage: Boolean;

    FSampleRate: Double;
    FHighPassCutoffHz: Double;
    FLastPeakTimeMs: Int64;
    FLastPeakVal: Double;
    FThreshold: Double;
    FBelowThreshold: Boolean;
    FPeakCandidate: Boolean;
    FCandidateTimeMs: Int64;
    FCurrentBPM: Integer;
    FInstantBPM: Double;
    FLastRRIntervalMs: Double;
    FRRHistory: array[0..15] of Double;
    FRRIndex: Integer;
    FRRCount: Integer;

    FRecentBuffer: array[0..255] of Double;
    FRecentIdx: Integer;
    FRecentFull: Boolean;
    procedure SetHighPassCutoffHz(Value: Double);
    procedure ResetBeatDetection;

  public
    procedure SetNotch(Value: Boolean);
    constructor Create(ASampleRate: Double = 500.0);
    destructor Destroy; override;

    procedure Reset;
    function ProcessSample(const ARawValue: Double; const ATimestampMs: Int64; const ALeadsOff: Boolean): TECGRecord;
    function GetCurrentStats: TECGStats;

    property EnableHighPass: Boolean read FEnableHighPass write FEnableHighPass;
    property EnableLowPass: Boolean read FEnableLowPass write FEnableLowPass;
    property EnableBpmAverage: Boolean read FEnableBpmAverage write FEnableBpmAverage;
    property SampleRate: Double read FSampleRate;
    property HighPassCutoffHz: Double read FHighPassCutoffHz write SetHighPassCutoffHz;
    property EnableNotch: Boolean read FEnableNotch write SetNotch;
    property SignalValid: Boolean read FSignalValid;
    property SignalIssue: String read FSignalIssue;
    property CurrentBPM: Integer read FCurrentBPM;
    property Threshold: Double read FThreshold write FThreshold;
  end;

implementation

constructor TECGProcessor.Create(ASampleRate: Double = 500.0);
begin
  inherited Create;
  FSampleRate := ASampleRate;
  if FSampleRate < 125.0 then
    raise Exception.Create('ECG processor requires at least 125 samples/s');

  FHighPassCutoffHz := 0.5;
  FHighPass := TECGBiquad.Create(fkHighPass, FSampleRate, FHighPassCutoffHz, Sqrt(0.5));
  FLowPass := TECGBiquad.Create(fkLowPass, FSampleRate, 40, Sqrt(0.5));
  FNotch := TECGBiquad.Create(fkNotch, FSampleRate, 60, 30);
  FEnableNotch := False;

  FBpmAverager := TAverageFilter.Create(nil);
  FBpmAverager.WindowSize := 8; // Média móvel curta para resposta rápida

  FNumPS := TNumPS.Create(nil);

  FEnableHighPass := True;
  FEnableLowPass := True;
  FEnableBpmAverage := True;

  Reset;
end;

destructor TECGProcessor.Destroy;
begin
  FNotch.Free;
  FHighPass.Free;
  FLowPass.Free;
  FBpmAverager.Free;
  FNumPS.Free;
  inherited Destroy;
end;

procedure TECGProcessor.SetHighPassCutoffHz(Value: Double);
var NewFilter: TECGBiquad;
begin
  if IsNan(Value) or IsInfinite(Value) or (Value <= 0) or
     (Value >= FSampleRate / 2) then
    raise EArgumentException.Create('Corte passa-altas deve estar entre zero e metade da taxa de amostragem');
  if FHighPassCutoffHz = Value then Exit;
  NewFilter := TECGBiquad.Create(fkHighPass, FSampleRate, Value, Sqrt(0.5));
  FHighPass.Free;
  FHighPass := NewFilter;
  FHighPassCutoffHz := Value;
  Reset;
end;

procedure TECGProcessor.SetNotch(Value: Boolean);
begin
  if FEnableNotch=Value then Exit;
  FEnableNotch := Value;
  Reset;
end;

procedure TECGProcessor.Reset;
begin
  FHaveSample := False; FSignalValid := False;
  FClippedSamples := 0;
  FSignalIssue := 'Estabilizando sinal';
  FEnvelope := 0; FNotch.Reset;
  FHighPass.Reset;
  FLowPass.Reset;
  ResetBeatDetection;
  FThreshold := 80.0; // Limiar inicial de pico sobre o sinal filtrado centralizado em zero

  FRecentIdx := 0;
  FRecentFull := False;
  FillChar(FRecentBuffer, SizeOf(FRecentBuffer), 0);
end;

procedure TECGProcessor.ResetBeatDetection;
begin
  FBpmAverager.Reset;
  FEnvelope := 0;
  FThreshold := 80.0;
  FLastPeakTimeMs := 0;
  FLastPeakVal := 0;
  FBelowThreshold := True;
  FPeakCandidate := False;
  FCurrentBPM := 0;
  FInstantBPM := 0;
  FLastRRIntervalMs := 0;
  FRRIndex := 0; FRRCount := 0;
  FillChar(FRRHistory, SizeOf(FRRHistory), 0);
end;

function TECGProcessor.ProcessSample(const ARawValue: Double; const ATimestampMs: Int64; const ALeadsOff: Boolean): TECGRecord;
var
  Filtered: Double;
  TimeDiff: Int64;
  CalculatedBPM: Double;
begin
  Result.RawValue := ARawValue;
  Result.TimestampMs := ATimestampMs;
  Result.LeadsOff := ALeadsOff;
  Result.IsPeak := False;

  if FHaveSample and ((ATimestampMs <= FLastSampleMs) or
    (ATimestampMs-FLastSampleMs > Max(4, Round(3000.0/FSampleRate)))) then Reset;
  if ALeadsOff then
  begin
    Reset;
    FSignalIssue := 'Eletrodos soltos';
    Result.FilteredValue := 0.0;
    Exit;
  end;

  if IsNan(ARawValue) or IsInfinite(ARawValue) then
  begin
    Reset;
    FSignalIssue := 'Amostra invalida';
    Result.FilteredValue := 0;
    Exit;
  end;

  if (ARawValue<=1) or (ARawValue>=1022) then
  begin
    Inc(FClippedSamples);
    // At least 20 ms of consecutive clipping requires a full filter restart.
    if not FHaveSample or (FClippedSamples>=Max(2,Ceil(FSampleRate*0.020))) then
    begin
      Reset;
      FSignalIssue := 'Sinal saturado';
      Result.FilteredValue := 0;
      Exit;
    end;
    // Keep filter history for brief clipping, but invalidate this region and
    // discard RR intervals across it. Never interpolate or publish fake beats.
    ResetBeatDetection;
    FSettleUntil := Max(FSettleUntil,ATimestampMs+250);
    FSignalIssue := 'Saturacao / recuperando';
  end
  else FClippedSamples := 0;

  if not FHaveSample then
  begin
    FOffset := ARawValue;
    FSettleUntil := ATimestampMs+2000;
    FHaveSample := True;
    FSignalIssue := 'Estabilizando sinal';
  end;
  FLastSampleMs := ATimestampMs;
  FSignalValid := ATimestampMs>=FSettleUntil;
  if FSignalValid then FSignalIssue := '';
  Filtered := ARawValue-FOffset;

  // 1. Filtro Passa-Altas (remove drift / baseline wander)
  if FEnableHighPass then
    Filtered := FHighPass.Process(Filtered);

  // 2. Passa-baixas de 40 Hz; rejeicao seletiva de rede depende do notch.
  if FEnableLowPass then
    Filtered := FLowPass.Process(Filtered);

  if FEnableNotch then Filtered := FNotch.Process(Filtered);
  Result.FilteredValue := Filtered;
  if not FSignalValid then Exit;
  FEnvelope := Max(Abs(Filtered), FEnvelope*Exp(-1/(FSampleRate*2)));
  FThreshold := Max(8, FEnvelope*0.5);

  // Armazena no buffer recente para estatísticas com TNumPS
  FRecentBuffer[FRecentIdx] := Filtered;
  Inc(FRecentIdx);
  if FRecentIdx > High(FRecentBuffer) then
  begin
    FRecentIdx := 0;
    FRecentFull := True;
  end;

  // 3. Detecção de Complexo QRS / Pico R
  // Período refratário: no mínimo 250ms entre batimentos (limite superior fisiológico ~240 bpm)
  TimeDiff := ATimestampMs - FLastPeakTimeMs;

  if FBelowThreshold and (Abs(Filtered) > FThreshold) and (TimeDiff > 250) then
  begin
    FPeakCandidate := True;
    FCandidateTimeMs := ATimestampMs;
    FBelowThreshold := False;
  end;

  if FPeakCandidate and (Abs(Filtered) < FThreshold*0.6) then
  begin
    FPeakCandidate := False;
    FBelowThreshold := True;
  end;

  // Experimental pulse-width gate: a short impulse must not become a beat.
  // RR timing uses the original crossing, independent of confirmation delay.
  if FPeakCandidate and (ATimestampMs-FCandidateTimeMs >= 18) then
  begin
    FPeakCandidate := False;
    Result.IsPeak := True;
    FBelowThreshold := False;
    FLastPeakVal := Filtered;
    TimeDiff := FCandidateTimeMs-FLastPeakTimeMs;

    if FLastPeakTimeMs > 0 then
    begin
      FLastRRIntervalMs := TimeDiff;
      CalculatedBPM := 60000.0 / TimeDiff;

      // Filtra batimentos fisiologicamente válidos (30 a 240 bpm)
      if (CalculatedBPM >= 30.0) and (CalculatedBPM <= 240.0) then
      begin
        FInstantBPM := CalculatedBPM;

        if FEnableBpmAverage then
          FCurrentBPM := Round(FBpmAverager.Process(CalculatedBPM))
        else
          FCurrentBPM := Round(CalculatedBPM);

        FRRHistory[FRRIndex] := FLastRRIntervalMs;
        FRRIndex := (FRRIndex + 1) mod 16;
        if FRRCount < 16 then Inc(FRRCount);
      end;
    end;

    FLastPeakTimeMs := FCandidateTimeMs;

  end
  else if not FBelowThreshold and (Abs(Filtered) < (FThreshold * 0.6)) then
  begin
    FBelowThreshold := True;
  end;

  // Se passou mais de 3 segundos sem batimento, o BPM decai
  if (FLastPeakTimeMs > 0) and ((ATimestampMs - FLastPeakTimeMs) > 3000) then
  begin
    FCurrentBPM := 0;
    FInstantBPM := 0.0;
    // Reduz limiar para tentar recapturar
    FThreshold := Max(30.0, FThreshold * 0.98);
  end;
end;

function TECGProcessor.GetCurrentStats: TECGStats;
var
  DataSize, I: Integer;
  Arr: TArray;
begin
  Result.BPM := FCurrentBPM;
  Result.InstantBPM := FInstantBPM;
  Result.RRIntervalMs := FLastRRIntervalMs;
  Result.RRStdDev := 0.0;
  Result.MinVal := 0.0;
  Result.MaxVal := 0.0;
  Result.MeanVal := 0.0;
  Result.Amplitude := 0.0;

  if FRecentFull then
    DataSize := Length(FRecentBuffer)
  else
    DataSize := FRecentIdx;

  if DataSize > 1 then
  begin
    SetLength(Arr, DataSize);
    for I := 0 to DataSize - 1 do
      Arr[I] := FRecentBuffer[I];

    // Estatísticas via TNumPS (do projeto CHATGPT)
    Result.MinVal := FNumPS.Min(Arr);
    Result.MaxVal := FNumPS.Max(Arr);
    Result.MeanVal := FNumPS.Mean(Arr);
    Result.Amplitude := Result.MaxVal - Result.MinVal;
  end;

  // Cálculo da variabilidade RR (desvio padrão)
  if FRRCount > 2 then
  begin
    SetLength(Arr, FRRCount);
    for I := 0 to FRRCount - 1 do
      Arr[I] := FRRHistory[I];
    Result.RRStdDev := FNumPS.Std(Arr);
  end;

  if FCurrentBPM = 0 then
  begin
    Result.Status := hsDisconnected;
    Result.StatusText := 'Aguardando Sinal / Leads Off';
  end
  else if FCurrentBPM < 60 then
  begin
    Result.Status := hsBradycardia;
    Result.StatusText := 'Bradicardia';
  end
  else if FCurrentBPM > 100 then
  begin
    Result.Status := hsTachycardia;
    Result.StatusText := 'Taquicardia';
  end
  else
  begin
    Result.Status := hsNormal;
    Result.StatusText := 'Frequencia entre 60 e 100 bpm';
  end;
end;

end.
