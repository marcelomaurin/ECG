program test_ecg_signal_quality;
{$mode objfpc}{$H+}
uses SysUtils, Math, ecgdsp, ecgtypes, ecgsource, ecgsimulator;
var D: TECGProcessor; R: TECGRecord; Rate: Double;
    Index, J, K, Count: Integer; T, ClipTime: Int64;
    Params: TECGWaveParameters; Source: TSimulatedECGSource; S: TECGSample;
    Rhythm: TECGRhythmType; X: Double;
procedure Check(Value: Boolean; const Msg: String);
begin if not Value then raise Exception.Create(Msg); end;
procedure Feed(X: Double; Off: Boolean = False);
begin
  T:=Round(Index*1000/Rate);
  R:=D.ProcessSample(X,T,Off);
  Inc(Index);
end;
procedure Wave;
var X: Double;
begin
  X:=337+250*Exp(-Sqr((Frac(Index/Rate)-0.35)/0.018));
  Feed(X);
end;
procedure WaveFor(Seconds: Double);
var I: Integer;
begin for I:=1 to Round(Rate*Seconds) do Wave; end;
begin
  for J:=0 to 2 do
  begin
    case J of 0: Rate:=160; 1: Rate:=187.5; else Rate:=500; end;
    D:=TECGProcessor.Create(Rate); Index:=0;
    try
      WaveFor(10);
      Check(D.SignalValid and (Abs(D.CurrentBPM-60)<=1),'Reference waveform at measured rate');
      Feed(0); ClipTime:=T;
      Check((R.RawValue=0) and not R.IsPeak and not D.SignalValid and
        (D.CurrentBPM=0),'Clipping retained as raw data, no peak or stale BPM');
      Check(Pos('Satura',D.SignalIssue)>0,'Saturation reason visible');
      Count:=Ceil(Rate*0.30);
      for K:=1 to Count do
      begin
        Wave;
        if T<ClipTime+250 then
          Check(not D.SignalValid and not R.IsPeak,'Recovery suppresses transient peaks')
        else Check(D.SignalValid,'Brief clipping recovers after 250 ms');
      end;
      WaveFor(5);
      Check(Abs(D.CurrentBPM-60)<=1,'BPM recovers from short clipping');
      Feed(1023);
      Check(not D.SignalValid and not R.IsPeak,'Upper rail is also invalid');
      WaveFor(3);
      Check(D.SignalValid and (Abs(D.CurrentBPM-60)<=1),'Upper rail recovery');
      // 30 ms at the ADC rail must retain the full two-second settling period.
      for K:=1 to Ceil(Rate*0.030) do Feed(0);
      WaveFor(0.5);
      Check(not D.SignalValid and (D.CurrentBPM=0),'Sustained clipping restarts full settling');
      WaveFor(4);
      Check(D.SignalValid and (Abs(D.CurrentBPM-60)<=1),'Sustained clipping eventually recovers');
      // Repeated isolated faults must not keep the filter in permanent startup.
      for K:=1 to 4 do
      begin
        Feed(0);
        WaveFor(3);
        Check(D.SignalValid and (Abs(D.CurrentBPM-60)<=1),'Repeated isolated clipping recovery');
      end;
      Feed(337,True);
      Check(not D.SignalValid and (D.CurrentBPM=0) and
        (D.SignalIssue='Eletrodos soltos'),'Lead-off stays explicit');
      WaveFor(0.5);
      Check(not D.SignalValid,'Lead-off still requires full settling');
      WaveFor(4);
      Check(D.SignalValid,'Lead-off recovery');
      Inc(Index,Round(Rate*2)); Wave;
      Check(not D.SignalValid and (D.CurrentBPM=0),'Transport gaps still reset filters');
      WaveFor(0.5);
      Check(not D.SignalValid,'Gaps cannot use short clipping recovery');
    finally D.Free; end;
    WriteLn('PASS: short/sustained clipping, BPM recovery, no artifact peaks, lead-off and gaps at ',Rate:0:1,' Hz');
  end;
  // Reject narrow non-clipped spikes even when accompanied by mains noise.
  D:=TECGProcessor.Create(500); Rate:=500; Index:=0; Count:=0;
  try
    D.EnableNotch:=True; D.HighPassCutoffHz:=1;
    for K:=0 to 9999 do
    begin
      X:=337+40*Sin(2*Pi*60*K/500)+250*Exp(-Sqr((Frac(K/500.0)-0.35)/0.003));
      Feed(X);
      if R.IsPeak then Inc(Count);
    end;
    Check(D.SignalValid and (Count=0) and (D.CurrentBPM=0),
      'Narrow spikes plus 60 Hz noise cannot become beats');
  finally D.Free; end;
  // Width qualification must preserve the simulator's regular reference rates.
  for J:=0 to 3 do
  begin
    case J of
      0: Rhythm:=rtNormal;
      1: Rhythm:=rtSinusBradycardia;
      2: Rhythm:=rtSinusTachycardia;
      else Rhythm:=rtSupraventricularTachycardia;
    end;
    Params:=GetDefaultWaveParameters(Rhythm);
    Params.PowerLine60Hz:=True;
    Source:=TSimulatedECGSource.Create(Params);
    D:=TECGProcessor.Create(500);
    try
      D.EnableNotch:=True; D.HighPassCutoffHz:=1;
      for K:=0 to 14999 do
      begin
        S:=Source.ComputeNextSample(0);
        R:=D.ProcessSample(S.RawValue,S.TimestampUS div 1000,False);
      end;
      Check(D.SignalValid and (Abs(D.CurrentBPM-Params.HeartRate)<5),
        'Width gate preserves synthetic '+RhythmTypeToCode(Rhythm));
    finally D.Free; Source.Free; end;
  end;
  WriteLn('PASS: narrow impulse rejection, 60 Hz noise and reference rhythms 48/72/130/180 BPM');
end.
