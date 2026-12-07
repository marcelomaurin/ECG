unit ecgsource;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Math, syncobjs,
  serial, ecgtypes, ecgprotocol, ecgcalibration;

type
  { Tipos de Ritmo Simulados }
  TECGRhythmType = (
    rtNormal,
    rtAtrialFibrillation,
    rtPVC,
    rtPAC,
    rtSinusTachycardia,
    rtSinusBradycardia,
    rtAtrialFlutter,
    rtSupraventricularTachycardia,
    rtVentricularTachycardia,
    rtVentricularFibrillation,
    rtAVBlock1,
    rtAVBlock2Mobitz1,
    rtAVBlock2Mobitz2,
    rtAVBlock3,
    rtVentricularBigeminy,
    rtTorsadesDePointes,
    rtSTSegmentElevation,
    rtPacemakerVVI,
    rtSinusPause
  );

  { Nivel de Qualidade de Sinal }
  TECGQualityLevel = (
    qlExcellent,
    qlGood,
    qlRegular,
    qlPoor
  );

  { Estrutura Padronizada da Amostra (Hardware e Simulador) }
  TECGSample = record
    TimestampUS: Int64;
    SampleRateHz: Double; // Rate attached to hardware samples, including queued batches.
    RawValue: Double;
    FilteredValue: Double;
    LeadOff: Boolean;
    IsSimulated: Boolean;
    ExpectedClass: String; // Beat label: N, S, V, Q; independent of rhythm.
    ExpectedRhythm: String; // Synthetic rhythm provenance, not a diagnosis.
    IsPeak: Boolean;
    Discontinuity, SignalInvalid: Boolean;
  end;

  PECGSample = ^TECGSample;

  { Parametros Didaticos da Onda ECG }
  TECGWaveParameters = record
    RhythmType: TECGRhythmType;
    HeartRate: Double;
    PAmplitude: Double;
    PDuration: Double;
    PRInterval: Double;
    QAmplitude: Double;
    RAmplitude: Double;
    SAmplitude: Double;
    QRSDuration: Double;
    TAmplitude: Double;
    TDuration: Double;
    QTInterval: Double;
    NoiseLevel: Double;        // 0.0 a 1.0
    BaselineDrift: Double;     // 0.0 a 1.0
    PowerLine60Hz: Boolean;    // Ruido de rede 60 Hz
    Quality: TECGQualityLevel;
    PVCFrequency: Integer;     // Batimentos normais entre PVCs (ex: 6)
    STElevation: Double;       // Desnivelamento do segmento ST (unidades ADC)
    EMGNoiseLevel: Double;     // Ruido muscular de alta frequencia (0.0 a 1.0)
    StochasticEctopy: Boolean; // Ectopias aleatorias em vez de periodicidade fixa
    SimulateLeadOff: Boolean;  // Simula desconexao intermitente de eletrodos
  end;

  { Interface Comum para Aquisicao de Dados }
  IECGSource = interface
    ['{789A5F12-3D2E-4A6B-91C0-7456789ABCDE}']
    procedure Start;
    procedure Stop;
    function ReadSample(out ASample: TECGSample): Boolean;
    function ReadAllSamples(var AList: array of TECGSample): Integer;
    function IsRunning: Boolean;
    function GetSampleRate: Double;
    function GetDescription: String;
    function IsHardware: Boolean;
  end;

  { Implementacao de Aquisicao Serial (Hardware Real AD8232) }
  TSerialECGSource = class(TInterfacedObject, IECGSource)
  private
    FPortName: String;
    FBaudRate: Integer;
    FSerialHandle: TSerialHandle;
    FIsRunning: Boolean;
    FLock: TCriticalSection;
    FThread: TThread;
    FParser: TECGProtocol;
    FCalibration: TECGRateCalibration;
    FClock: TECGSampleClock;
    FClockReady, FHaveStream, FStreamLegacy: Boolean;
    FSampleRate: Double;
    FCalibrationText: String;

    FQueue: array[0..4095] of TECGSample;
    FQueueHead: Integer;
    FQueueTail: Integer;

    procedure PushSample(const S: TECGSample);
    procedure ResetStream;
  public
    constructor Create(const APort: String; ABaud: Integer = 9600);
    // Transport-independent receive entrypoint; NowMs must be monotonic.
    // Only the serial worker calls it while running.
    procedure ReceiveBytes(const Buffer: array of Byte; Count: Integer; NowMs: QWord);
    destructor Destroy; override;

    procedure Start;
    procedure Stop;
    function ReadSample(out ASample: TECGSample): Boolean;
    function ReadAllSamples(var AList: array of TECGSample): Integer;
    function IsRunning: Boolean;
    function GetSampleRate: Double;
    function GetDescription: String;
    function IsHardware: Boolean;
  end;

const
  ECG_SAMPLE_RATE = 500;
  // Display/export order follows the reference chart.
  ECG_RHYTHMS: array[0..18] of TECGRhythmType = (
    rtNormal, rtSinusBradycardia, rtSinusTachycardia,
    rtAtrialFibrillation, rtAtrialFlutter, rtSupraventricularTachycardia,
    rtPAC, rtPVC, rtVentricularBigeminy,
    rtVentricularTachycardia, rtTorsadesDePointes, rtVentricularFibrillation,
    rtAVBlock1, rtAVBlock2Mobitz1, rtAVBlock2Mobitz2, rtAVBlock3,
    rtSTSegmentElevation, rtPacemakerVVI, rtSinusPause
  );

function RhythmTypeToString(RT: TECGRhythmType): String;
function RhythmTypeToCode(RT: TECGRhythmType): String;
function RhythmDatasetFolder(RT: TECGRhythmType): String;

implementation

function RhythmTypeToString(RT: TECGRhythmType): String;
begin
  case RT of
    rtNormal: Result := 'Ritmo Normal (Sinusal)';
    rtAtrialFibrillation: Result := 'Fibrilacao Atrial (AFib)';
    rtPVC: Result := 'Extrassistole Ventricular (PVC)';
    rtPAC: Result := 'Extrassistole Atrial (PAC)';
    rtSinusTachycardia: Result := 'Taquicardia Sinusal';
    rtSinusBradycardia: Result := 'Bradicardia Sinusal';
    rtAtrialFlutter: Result := 'Flutter Atrial (4:1)';
    rtSupraventricularTachycardia: Result := 'Taquicardia Supraventricular';
    rtVentricularTachycardia: Result := 'Taquicardia Ventricular';
    rtVentricularFibrillation: Result := 'Fibrilacao Ventricular';
    rtAVBlock1: Result := 'Bloqueio AV 1o Grau';
    rtAVBlock2Mobitz1: Result := 'Bloqueio AV 2o Grau (Mobitz I)';
    rtAVBlock2Mobitz2: Result := 'Bloqueio AV 2o Grau (Mobitz II)';
    rtAVBlock3: Result := 'Bloqueio AV Total (3o Grau)';
    rtVentricularBigeminy: Result := 'Bigeminismo Ventricular';
    rtTorsadesDePointes: Result := 'Torsades de Pointes';
    rtSTSegmentElevation: Result := 'Supradesnivelamento ST (STEMI)';
    rtPacemakerVVI: Result := 'Ritmo de Marcapasso (VVI)';
    rtSinusPause: Result := 'Pausa Sinusal';
  else
    Result := 'Desconhecido';
  end;
end;

function RhythmTypeToCode(RT: TECGRhythmType): String;
begin
  case RT of
    rtNormal: Result := 'N';
    rtAtrialFibrillation: Result := 'AFIB';
    rtPVC: Result := 'PVC';
    rtPAC: Result := 'PAC';
    rtSinusTachycardia: Result := 'TACHY';
    rtSinusBradycardia: Result := 'BRADY';
    rtAtrialFlutter: Result := 'AFLUT';
    rtSupraventricularTachycardia: Result := 'SVT';
    rtVentricularTachycardia: Result := 'VT';
    rtVentricularFibrillation: Result := 'VFIB';
    rtAVBlock1: Result := 'BAV1';
    rtAVBlock2Mobitz1: Result := 'BAV2M1';
    rtAVBlock2Mobitz2: Result := 'BAV2M2';
    rtAVBlock3: Result := 'BAV3';
    rtVentricularBigeminy: Result := 'BIGEM';
    rtTorsadesDePointes: Result := 'TDP';
    rtSTSegmentElevation: Result := 'STEMI';
    rtPacemakerVVI: Result := 'PACE';
    rtSinusPause: Result := 'PAUSE';
  else
    Result := 'Q';
  end;
end;

function RhythmDatasetFolder(RT: TECGRhythmType): String;
begin
  case RT of
    rtNormal: Result := 'normal';
    rtSinusBradycardia: Result := 'bradycardia';
    rtSinusTachycardia: Result := 'tachycardia';
    rtAtrialFibrillation: Result := 'afib';
    rtAtrialFlutter: Result := 'atrial_flutter';
    rtSupraventricularTachycardia: Result := 'svt';
    rtPAC: Result := 'pac';
    rtPVC: Result := 'pvc';
    rtVentricularTachycardia: Result := 'vt';
    rtVentricularFibrillation: Result := 'vfib';
    rtAVBlock1: Result := 'av_block_1';
    rtAVBlock2Mobitz1: Result := 'av_block_2_mobitz1';
    rtAVBlock2Mobitz2: Result := 'av_block_2_mobitz2';
    rtAVBlock3: Result := 'av_block_3';
    rtVentricularBigeminy: Result := 'bigeminy';
    rtTorsadesDePointes: Result := 'torsades';
    rtSTSegmentElevation: Result := 'stemi';
    rtPacemakerVVI: Result := 'pacemaker_vvi';
    rtSinusPause: Result := 'sinus_pause';
  end;
end;

{ Thread Interna de Leitura da Porta Serial }
type
  TSerialWorkerThread = class(TThread)
  private
    FOwner: TSerialECGSource;
  protected
    procedure Execute; override;
  public
    constructor Create(AOwner: TSerialECGSource);
  end;

constructor TSerialWorkerThread.Create(AOwner: TSerialECGSource);
begin
  inherited Create(True);
  FOwner := AOwner;
  FreeOnTerminate := False;
end;

procedure TSerialWorkerThread.Execute;
var
  Buffer: array[0..255] of Byte;
  BytesRead: Integer;
begin
  while not Terminated do
  begin
    BytesRead := SerReadTimeout(FOwner.FSerialHandle, Buffer, SizeOf(Buffer), 10);
    FOwner.ReceiveBytes(Buffer, BytesRead, GetTickCount64);
  end;
end;

{ TSerialECGSource }

constructor TSerialECGSource.Create(const APort: String; ABaud: Integer);
begin
  inherited Create;
  FPortName := APort;
  FBaudRate := ABaud;
  FSerialHandle := 0;
  FIsRunning := False;
  FLock := TCriticalSection.Create;
  FQueueHead := 0;
  FQueueTail := 0;
  FThread := nil;
  FCalibration := TECGRateCalibration.Create;
  FClock := TECGSampleClock.Create;
  ResetStream;
end;

destructor TSerialECGSource.Destroy;
begin
  Stop;
  FParser.Free; FCalibration.Free; FClock.Free;
  FLock.Free;
  inherited Destroy;
end;

procedure TSerialECGSource.ResetStream;
begin
  FreeAndNil(FParser);
  FParser := TECGProtocol.Create;
  FCalibration.Reset;
  FClockReady := False; FHaveStream := False; FStreamLegacy := True;
  FLock.Acquire;
  try
    FQueueHead := 0; FQueueTail := 0;
    FSampleRate := 0; FCalibrationText := FCalibration.StatusText;
  finally FLock.Release; end;
end;

procedure TSerialECGSource.ReceiveBytes(const Buffer: array of Byte; Count: Integer; NowMs: QWord);
var
  Frames: array[0..255] of TECGSerialFrame;
  Frame: TECGSerialFrame;
  Sample: TECGSample;
  I, N, LegacyCount: Integer;
  LeadOff, Gap, Mixed, WasReady, HadStream: Boolean;
  Rate: Double;
  Text: String;
begin
  N := 0; LegacyCount := 0; LeadOff := False; Gap := False; Mixed := False;
  for I := 0 to Min(256, Min(Count, Length(Buffer)))-1 do
    if FParser.Feed(Char(Buffer[I]), Frame) then
    begin
      HadStream := FHaveStream;
      if FHaveStream and (FStreamLegacy <> Frame.IsLegacy) then
      begin
        FCalibration.Reset; FClockReady := False; Mixed := N > 0;
        Frame.Discontinuity := True;
      end;
      FHaveStream := True; FStreamLegacy := Frame.IsLegacy;
      Frames[N] := Frame; Inc(N);
      if Frame.IsLegacy then
      begin
        Inc(LegacyCount);
        LeadOff := LeadOff or Frame.LeadOff;
        // First frame is a normal boundary, not a transport failure.
        Gap := Gap or (Frame.Discontinuity and HadStream);
      end;
    end;
  if FStreamLegacy or not FHaveStream then
  begin
    WasReady := FCalibration.Rate > 0;
    FCalibration.Observe(NowMs, LegacyCount, LeadOff, Gap or Mixed);
    Rate := FCalibration.Rate; Text := FCalibration.StatusText;
    if (Rate = 0) or not WasReady then
    begin
      FClockReady := False;
      N := 0; // Calibration frames never enter DSP, recording or BPM.
    end;
  end
  else
  begin
    Rate := 500; Text := 'Protocolo com timestamps: 500 Hz';
    if Mixed then N := 0;
  end;
  FLock.Acquire;
  try
    FSampleRate := Rate; FCalibrationText := Text;
    if Rate = 0 then begin FQueueHead := 0; FQueueTail := 0; end;
  finally FLock.Release; end;
  for I := 0 to N-1 do
  begin
    Sample := Default(TECGSample);
    Sample.SampleRateHz := Rate;
    if Frames[I].IsLegacy then
    begin
      if not FClockReady then
      begin
        FClock.Start(Int64(NowMs)*1000, Rate);
        Frames[I].Discontinuity := True; FClockReady := True;
      end;
      Sample.TimestampUS := FClock.Next;
    end
    else Sample.TimestampUS := Frames[I].TimestampUS;
    Sample.RawValue := Frames[I].ADC;
    Sample.LeadOff := Frames[I].LeadOff;
    Sample.Discontinuity := Frames[I].Discontinuity;
    Sample.SignalInvalid := Sample.LeadOff;
    Sample.ExpectedClass := 'REAL'; Sample.ExpectedRhythm := 'REAL';
    PushSample(Sample);
  end;
end;

procedure TSerialECGSource.PushSample(const S: TECGSample);
var
  NextHead: Integer;
begin
  FLock.Acquire;
  try
    NextHead := (FQueueHead + 1) mod Length(FQueue);
    if NextHead <> FQueueTail then
    begin
      FQueue[FQueueHead] := S;
      FQueueHead := NextHead;
    end
    else
    begin
      FQueueTail := (FQueueTail + 1) mod Length(FQueue);
      FQueue[FQueueTail].Discontinuity := True;
      FQueue[FQueueHead] := S;
      FQueueHead := NextHead;
    end;
  finally
    FLock.Release;
  end;
end;

procedure TSerialECGSource.Start;
var
  CleanPort: String;
begin
  if FIsRunning then Exit;
  ResetStream;

  CleanPort := Trim(FPortName);
  {$IFDEF MSWINDOWS}
  if (Pos('\\.\', CleanPort) <> 1) and (Length(CleanPort) > 4) then
    CleanPort := '\\.\' + CleanPort;
  {$ENDIF}

  FSerialHandle := SerOpen(CleanPort);
  if FSerialHandle > 0 then
  begin
    SerSetParams(FSerialHandle, FBaudRate, 8, NoneParity, 1, []);
    FIsRunning := True;
    FThread := TSerialWorkerThread.Create(Self);
    FThread.Start;
  end;
end;

procedure TSerialECGSource.Stop;
begin
  if FIsRunning then
  begin
    FIsRunning := False;
    if FThread <> nil then
    begin
      FThread.Terminate;
      FThread.WaitFor;
      FreeAndNil(FThread);
    end;
    if FSerialHandle > 0 then
    begin
      SerClose(FSerialHandle);
      FSerialHandle := 0;
    end;
  end;
end;

function TSerialECGSource.ReadSample(out ASample: TECGSample): Boolean;
begin
  Result := False;
  FLock.Acquire;
  try
    if FQueueHead <> FQueueTail then
    begin
      ASample := FQueue[FQueueTail];
      FQueueTail := (FQueueTail + 1) mod Length(FQueue);
      Result := True;
    end;
  finally
    FLock.Release;
  end;
end;

function TSerialECGSource.ReadAllSamples(var AList: array of TECGSample): Integer;
var
  MaxItems: Integer;
begin
  Result := 0;
  MaxItems := Length(AList);
  FLock.Acquire;
  try
    while (FQueueHead <> FQueueTail) and (Result < MaxItems) do
    begin
      AList[Result] := FQueue[FQueueTail];
      FQueueTail := (FQueueTail + 1) mod Length(FQueue);
      Inc(Result);
    end;
  finally
    FLock.Release;
  end;
end;

function TSerialECGSource.IsRunning: Boolean;
begin
  Result := FIsRunning;
end;

function TSerialECGSource.GetSampleRate: Double;
begin
  FLock.Acquire;
  try Result := FSampleRate; finally FLock.Release; end;
end;

function TSerialECGSource.GetDescription: String;
begin
  FLock.Acquire;
  try
    Result := 'Serial ' + FPortName + ' @ ' + IntToStr(FBaudRate) + ' | ' + FCalibrationText;
  finally FLock.Release; end;
end;

function TSerialECGSource.IsHardware: Boolean;
begin
  Result := True;
end;

end.
