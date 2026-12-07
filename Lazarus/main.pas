unit main;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics, Dialogs, ExtCtrls, StdCtrls,
  ComCtrls, Grids, Spin, Math, Process, fpjson, jsonparser,
  ecgtypes, ecgdsp, ecgserial, ecgaireport, ecgdatabase, ecgyolo,
  ecgsource, ecgsimulator, ecgsyntheticdataset;

type
  { TMainForm }
  TMainForm = class(TForm)
    // Cabecalho e Navegacao Superior
    pnHeader: TPanel;
    lblAppTitle: TLabel;
    lblAppSubtitle: TLabel;
    pnlNavButtons: TPanel;
    btnNavStep1: TButton;
    btnNavStep2: TButton;
    btnNavStep3: TButton;

    // Controle de Abas
    PageControlMain: TPageControl;
    tabStep1: TTabSheet;
    tabStep2: TTabSheet;
    tabStep3: TTabSheet;

    // Etapa 1: Colocacao dos Eletrodos
    pnStep1Content: TPanel;
    pnImageContainer: TPanel;
    imgElectrodes: TImage;
    pnInstructions: TPanel;
    lblStep1Title: TLabel;
    gbElectrodeGuide: TGroupBox;
    lblRA: TLabel;
    lblLA: TLabel;
    lblRL: TLabel;
    gbChecklist: TGroupBox;
    lblChecklistText: TLabel;
    btnGoToStep2: TButton;

    // Etapa 2: Aquisicao e Monitoramento
    pnStep2Center: TPanel;
    pnlSimBanner: TPanel;
    PaintBoxECG: TPaintBox;

    pnStep2Right: TPanel;
    gbSourceSelect: TGroupBox;
    lblTitleSource: TLabel;
    rbSourceHardware: TRadioButton;
    lblSourceHw: TLabel;
    rbSourceSimulation: TRadioButton;
    lblSourceSim: TLabel;

    pnlHardwareConfig: TPanel;
    gbHardwareConfig: TGroupBox;
    lblTitleHw: TLabel;
    lblPortHw: TLabel;
    cboPortHw: TComboBox;
    btnRefreshHwPorts: TButton;
    lblBaudHw: TLabel;
    cboBaudHw: TComboBox;
    btnConnectHw: TButton;

    pnlSimulationConfig: TPanel;
    gbSimulationConfig: TGroupBox;
    lblTitleSim: TLabel;
    lblSimRhythm: TLabel;
    cboSimRhythm: TComboBox;
    lblSimBPM: TLabel;
    spnSimBPM: TSpinEdit;
    lblQuality: TLabel;
    cboQuality: TComboBox;
    chkPowerLine60Hz: TCheckBox;
    lblPowerLine60Hz: TLabel;
    btnStartSimulation: TButton;
    btnGenDataset: TButton;

    gbBPMStep2: TGroupBox;
    lblTitleBPM: TLabel;
    lblBPMValue2: TLabel;
    lblBPMUnit2: TLabel;
    lblHeartStatus2: TLabel;
    lblSourceDesc: TLabel;

    gbSQLiteRecord: TGroupBox;
    lblTitleRecord: TLabel;
    lblPatient: TLabel;
    edtPatient: TEdit;
    btnRecordToggle: TButton;
    lblRecordStatus: TLabel;
    pbRecordProgress: TProgressBar;
    lblDBFile: TLabel;

    gbStageNav: TGroupBox;
    lblTitleGT: TLabel;
    lblGTGenerated: TLabel;
    lblGTDetected: TLabel;
    lblGTStatus: TLabel;
    btnGoToStep3: TButton;

    // Etapa 3: Analise YOLO 1D
    pnStep3Top: TPanel;
    lblExamInfo: TLabel;
    btnRunYOLO: TButton;
    btnRunPython: TButton;
    btnNewExam: TButton;

    pnStep3Client: TPanel;
    pnAnalysisGraphContainer: TPanel;
    PaintBoxAnalysis: TPaintBox;

    pnAnalysisBottom: TPanel;
    GridEvents: TStringGrid;
    pnSummaryCards: TPanel;
    gbYOLOSummary: TGroupBox;
    lblTotalEventsVal: TLabel;
    lblNormalEventsVal: TLabel;
    lblPVCEventsVal: TLabel;
    lblArrhythmiaVal: TLabel;
    lblYOLONote: TLabel;
    btnExportAnalysisCSV: TButton;

    // Componentes de Sistema
    StatusBar1: TStatusBar;
    TimerUI: TTimer;
    SaveDialog1: TSaveDialog;

    procedure btnConnectClick(Sender: TObject);
    procedure btnExportAnalysisCSVClick(Sender: TObject);
    procedure btnGenDatasetClick(Sender: TObject);
    procedure btnGoToStep2Click(Sender: TObject);
    procedure btnGoToStep3Click(Sender: TObject);
    procedure btnNavStepClick(Sender: TObject);
    procedure btnNewExamClick(Sender: TObject);
    procedure btnRecordToggleClick(Sender: TObject);
    procedure btnRefreshPortsClick(Sender: TObject);
    procedure btnRunPythonClick(Sender: TObject);
    procedure btnRunYOLOClick(Sender: TObject);
    procedure cboQualityChange(Sender: TObject);
    procedure cboSimRhythmChange(Sender: TObject);
    procedure chkSimControlsChange(Sender: TObject);
    procedure FormClose(Sender: TObject; var CloseAction: TCloseAction);
    procedure GlobalExceptionHandler(Sender: TObject; E: Exception);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure PaintBoxAnalysisPaint(Sender: TObject);
    procedure PaintBoxAnalysisResize(Sender: TObject);
    procedure PaintBoxECGPaint(Sender: TObject);
    procedure PaintBoxECGResize(Sender: TObject);
        procedure lblSourceHwClick(Sender: TObject);
    procedure lblSourceSimClick(Sender: TObject);
    procedure lblPowerLine60HzClick(Sender: TObject);
    procedure rbSourceChange(Sender: TObject);
    procedure spnSimBPMChange(Sender: TObject);
    procedure TimerUITimer(Sender: TObject);

  private
    FDSP: TECGProcessor;
    FBackBuffer: TBitmap;
    FAnalysisBuffer: TBitmap;
    FDatabase: TECGDatabase;

    // Interface comum de aquisicao (Serial ou Simulador)
    FCurrentSource: IECGSource;
    FSimParams: TECGWaveParameters;

    // Estado da varredura em tempo real
    FXPos: Integer;
    FPlotOriginUS: Int64;
    FHavePlot: Boolean;
    FLastPlotValid: Boolean;
    FLastY: Integer;
    FGain: Double;
    FUpdatingSimControls: Boolean;
    FSamplesCount: Int64;
    FLastStatsTick: QWord;
    FLastSampleTick: QWord;
    FNotchBox: TCheckBox;
    FHighPassBox: TComboBox;
    FInvertTraceBox: TCheckBox;


    // Gravacao SQLite
    FIsRecording: Boolean;
    FRecordStartTick: QWord;
    FRecordedExamId: Int64;
    FRecordedIsSimulated: Boolean;
    FRecordedRhythm: TECGRhythmType;
    FRecordedSamples: array[0..9999] of Double;
    FRecordedCount: Integer;
    FRecordedRate: Double;
    FRecordedQualityOK: Boolean;

    // Eventos detectados pelo YOLO 1D
    FYOLOEvents: TFPList;
    FYOLOSummary: TYOLO1DSummary;

    procedure NotchChanged(Sender: TObject);
    procedure HighPassChanged(Sender: TObject);
    procedure InvertTraceChanged(Sender: TObject);
    procedure InvertTraceLabelClick(Sender: TObject);
    function DisplayValue(Value: Double; IsSimulated: Boolean): Double;
    function SelectedHighPassCutoff: Double;
    procedure InitBackBuffer;
    procedure InitAnalysisBuffer;
    procedure DrawGrid(ACanvas: TCanvas; AWidth, AHeight: Integer);
    procedure RefreshPortsList;
    procedure StartAcquisition;
    procedure StopAcquisition;
    procedure DrawECGSample(const ASample: TECGSample; AIsPeak: Boolean);
    procedure UpdateStatsUI;
    procedure UpdateGroundTruthUI;
    procedure StartRecording;
    procedure StopRecording;
    procedure LoadExamToStage3(AExamId: Int64);
    procedure DrawAnalysisWaveform;
    procedure PopulateGridEvents;
  end;

var
  MainForm: TMainForm;

implementation

{$R *.lfm}

const
  COLOR_BG = $000F0D0B;
  COLOR_GRID_MAJOR = $00003810;
  COLOR_GRID_MINOR = $00002008;
  COLOR_ECG_TRACE = $0033FF55;
  COLOR_LEADS_OFF = $00FF8800;
  COLOR_PEAK_MARK = $0000E0FF;

procedure TMainForm.GlobalExceptionHandler(Sender: TObject; E: Exception);
var
  LogF: TextFile;
  LogPath: String;
begin
  try
    LogPath := ExtractFilePath(ParamStr(0)) + 'debug.log';
    AssignFile(LogF, LogPath);
    if FileExists(LogPath) then Append(LogF) else Rewrite(LogF);
    WriteLn(LogF, FormatDateTime('yyyy-mm-dd hh:nn:ss.zzz', Now) + ' [EXCEPTION] ' + E.ClassName + ': ' + E.Message);
    CloseFile(LogF);
  except
  end;
  ShowMessage('Erro inesperado: ' + E.ClassName + sLineBreak + E.Message);
end;

procedure TMainForm.FormCreate(Sender: TObject);
var
  ImgPath, DBPath, UpdateScript: String;
  UpdateProc: TProcess;
  RhythmIndex: Integer;
  FilterPanel: TPanel;
  FilterLabel, InvertLabel: TLabel;
begin
  Application.OnException := @GlobalExceptionHandler;
  Caption := Caption + ' | Filtros e polaridade';
  {$IFDEF MSWINDOWS}
  // Installs only official checksum-verified releases, after normal application exit.
  UpdateScript := ExtractFilePath(ParamStr(0)) + 'updates' + PathDelim + 'ecg_update.ps1';
  if FileExists(UpdateScript) then
  begin
    UpdateProc := TProcess.Create(nil);
    try
      UpdateProc.Executable := 'powershell.exe';
      UpdateProc.Parameters.Add('-NoProfile');
      UpdateProc.Parameters.Add('-NonInteractive');
      UpdateProc.Parameters.Add('-ExecutionPolicy');
      UpdateProc.Parameters.Add('Bypass');
      UpdateProc.Parameters.Add('-File');
      UpdateProc.Parameters.Add(UpdateScript);
      UpdateProc.Parameters.Add('-CurrentVersion');
      UpdateProc.Parameters.Add('1.3');
      UpdateProc.Parameters.Add('-AppPid');
      UpdateProc.Parameters.Add(IntToStr(GetProcessID));
      UpdateProc.Options := [poNoConsole];
      try UpdateProc.Execute; except end;
    finally
      UpdateProc.Free;
    end;
  end;
  {$ENDIF}
  FDSP := TECGProcessor.Create(500.0);
  FCurrentSource := nil;
  FSimParams := GetDefaultWaveParameters(rtNormal);
  cboSimRhythm.Items.Clear;
  for RhythmIndex := Low(ECG_RHYTHMS) to High(ECG_RHYTHMS) do
    cboSimRhythm.Items.Add(RhythmTypeToString(ECG_RHYTHMS[RhythmIndex]));
  cboSimRhythm.ItemIndex := 0;
  spnSimBPM.MinValue := 60;
  spnSimBPM.MaxValue := 100;
  FBackBuffer := TBitmap.Create;
  FAnalysisBuffer := TBitmap.Create;

  DBPath := ExtractFilePath(ParamStr(0)) + 'ecg_records.db';
  FDatabase := TECGDatabase.Create(DBPath);
  FDatabase.Open;

  FYOLOEvents := nil;
  FIsRecording := False;
  FRecordedExamId := 0;
  FRecordedCount := 0;
  FRecordedRate := 500;

  FXPos := 0;
  FLastY := 0;
  FGain := 0.45;
  FSamplesCount := 0;
  FLastStatsTick := 0;
  FNotchBox := TCheckBox.Create(Self);
  FNotchBox.Parent := gbHardwareConfig;
  FNotchBox.SetBounds(10, 134, 300, 24);
  FNotchBox.Caption := 'Filtro de rede 60 Hz (opcional)';
  FNotchBox.Checked := True;
  FNotchBox.Font.Color := clWhite;
  FNotchBox.OnChange := @NotchChanged;

  FilterPanel := TPanel.Create(Self);
  FilterPanel.Parent := pnStep2Center;
  FilterPanel.SetBounds(0, pnlSimBanner.Height, pnStep2Center.Width, 36);
  FilterPanel.Align := alTop;
  FilterPanel.BevelOuter := bvNone;
  FilterPanel.Color := COLOR_BG;
  FilterLabel := TLabel.Create(Self);
  FilterLabel.Parent := FilterPanel;
  FilterLabel.SetBounds(12, 10, 132, 20);
  FilterLabel.Caption := 'Filtro passa-altas:';
  FilterLabel.Font.Color := clWhite;
  FHighPassBox := TComboBox.Create(Self);
  FHighPassBox.Parent := FilterPanel;
  FHighPassBox.SetBounds(154, 6, 170, 24);
  FHighPassBox.Style := csDropDownList;
  FHighPassBox.Items.Add('0,5 Hz');
  FHighPassBox.Items.Add('1 Hz (padrao)');
  FHighPassBox.Items.Add('2 Hz');
  FHighPassBox.ItemIndex := 1;
  FHighPassBox.Hint := 'Atenua oscilacoes lentas. Cortes maiores tambem alteram a forma da onda.';
  FHighPassBox.ShowHint := True;
  FHighPassBox.OnChange := @HighPassChanged;
  FDSP.HighPassCutoffHz := SelectedHighPassCutoff;
  FDSP.EnableNotch := FNotchBox.Checked;

  FInvertTraceBox := TCheckBox.Create(Self);
  FInvertTraceBox.Parent := FilterPanel;
  FInvertTraceBox.SetBounds(344, 6, 20, 24);
  FInvertTraceBox.Caption := '';
  FInvertTraceBox.Checked := False;
  FInvertTraceBox.Enabled := rbSourceHardware.Checked;
  FInvertTraceBox.Hint := 'Inverte apenas a exibicao do hardware. Amostras e calculo do BPM permanecem iguais.';
  FInvertTraceBox.ShowHint := True;
  FInvertTraceBox.OnChange := @InvertTraceChanged;
  InvertLabel := TLabel.Create(Self);
  InvertLabel.Parent := FilterPanel;
  InvertLabel.SetBounds(370, 10, 220, 20);
  InvertLabel.Caption := 'Inverter tracado (hardware)';
  InvertLabel.Font.Color := clWhite;
  InvertLabel.OnClick := @InvertTraceLabelClick;

  // Carrega a imagem dos 3 pontos de eletrodos na Etapa 1
  ImgPath := ExtractFilePath(ParamStr(0)) + 'img' + PathDelim + 'eletrodos_3pontos.jpg';
  if not FileExists(ImgPath) then
    ImgPath := ExtractFilePath(ParamStr(0)) + '..' + PathDelim + 'docs' + PathDelim + 'img' + PathDelim + 'eletrodos_3pontos.jpg';

  if FileExists(ImgPath) then
  begin
    try
      imgElectrodes.Picture.LoadFromFile(ImgPath);
    except
    end;
  end;

  // Configura a Grid de eventos YOLO
  GridEvents.Cells[0, 0] := 'ID';
  GridEvents.Cells[1, 0] := 'Inicio (s)';
  GridEvents.Cells[2, 0] := 'Fim (s)';
  GridEvents.Cells[3, 0] := 'Duracao (ms)';
  GridEvents.Cells[4, 0] := 'Classe';
  GridEvents.Cells[5, 0] := 'Classificacao';
  GridEvents.Cells[6, 0] := 'Confianca';

  RefreshPortsList;
  InitBackBuffer;
  InitAnalysisBuffer;
  UpdateStatsUI;
  UpdateGroundTruthUI;

  // Inicializa em modo simulador
  rbSourceSimulation.Checked := True;
  pnlHardwareConfig.Visible := False;
  pnlSimulationConfig.Visible := True;
  pnlSimBanner.Visible := True;

  PageControlMain.ActivePageIndex := 0;
end;

procedure TMainForm.FormDestroy(Sender: TObject);
begin
  StopAcquisition;
  TYOLO1DDetector.FreeEventsList(FYOLOEvents);
  FAnalysisBuffer.Free;
  FBackBuffer.Free;
  FDatabase.Free;
  FDSP.Free;
end;

procedure TMainForm.FormClose(Sender: TObject; var CloseAction: TCloseAction);
begin
  StopAcquisition;
  CloseAction := caFree;
end;

procedure TMainForm.btnNavStepClick(Sender: TObject);
begin
  if Sender = btnNavStep1 then
    PageControlMain.ActivePageIndex := 0
  else if Sender = btnNavStep2 then
    PageControlMain.ActivePageIndex := 1
  else if Sender = btnNavStep3 then
    PageControlMain.ActivePageIndex := 2;
end;

procedure TMainForm.btnGoToStep2Click(Sender: TObject);
begin
  PageControlMain.ActivePageIndex := 1;
end;

procedure TMainForm.btnGoToStep3Click(Sender: TObject);
begin
  if FIsRecording then
    StopRecording;
  PageControlMain.ActivePageIndex := 2;
  if FRecordedCount > 0 then
    btnRunYOLOClick(nil);
end;

procedure TMainForm.btnNewExamClick(Sender: TObject);
begin
  PageControlMain.ActivePageIndex := 1;
  btnRecordToggle.Caption := '[o] Iniciar Gravacao (10s)';
  btnRecordToggle.Font.Color := clRed;
  lblRecordStatus.Caption := 'Pronto para Nova Gravacao';
  pbRecordProgress.Position := 0;
end;

procedure TMainForm.lblSourceHwClick(Sender: TObject);
begin
  rbSourceHardware.Checked := True;
end;

procedure TMainForm.lblSourceSimClick(Sender: TObject);
begin
  rbSourceSimulation.Checked := True;
end;

procedure TMainForm.lblPowerLine60HzClick(Sender: TObject);
begin
  chkPowerLine60Hz.Checked := not chkPowerLine60Hz.Checked;
end;

procedure TMainForm.rbSourceChange(Sender: TObject);
begin
  if (FCurrentSource <> nil) and FCurrentSource.IsRunning then
    StopAcquisition;

  pnlHardwareConfig.Visible := rbSourceHardware.Checked;
  pnlSimulationConfig.Visible := rbSourceSimulation.Checked;
  pnlSimBanner.Visible := rbSourceSimulation.Checked;

  if FInvertTraceBox <> nil then
    FInvertTraceBox.Enabled := rbSourceHardware.Checked;

  if rbSourceHardware.Checked then
  begin
    btnConnectHw.Caption := 'Conectar ao Arduino AD8232';
  end
  else
  begin
    btnStartSimulation.Caption := 'Iniciar Simulacao (500 Hz)';
  end;
  UpdateGroundTruthUI;
end;

procedure TMainForm.cboSimRhythmChange(Sender: TObject);
var
  MinRate, MaxRate: Integer;
begin
  if (cboSimRhythm.ItemIndex < Low(ECG_RHYTHMS)) or
     (cboSimRhythm.ItemIndex > High(ECG_RHYTHMS)) then Exit;
  if FIsRecording and (FCurrentSource <> nil) and not FCurrentSource.IsHardware then
    StopRecording;
  FSimParams := GetDefaultWaveParameters(ECG_RHYTHMS[cboSimRhythm.ItemIndex]);
  FUpdatingSimControls := True;
  try
    GetRhythmRateLimits(FSimParams.RhythmType, MinRate, MaxRate);
    spnSimBPM.MinValue := 0;
    spnSimBPM.MaxValue := 300;
    spnSimBPM.Value := Round(FSimParams.HeartRate);
    spnSimBPM.MinValue := MinRate;
    spnSimBPM.MaxValue := MaxRate;
    spnSimBPM.Enabled := FSimParams.RhythmType <> rtVentricularFibrillation;
    spnSimBPM.Hint := 'Frequencia ventricular simulada';
    if FSimParams.RhythmType = rtVentricularFibrillation then
      spnSimBPM.Hint := 'Fibrilacao ventricular nao tem BPM organizado';
    if FSimParams.RhythmType = rtAtrialFlutter then
      spnSimBPM.Hint := 'Flutter 4:1: frequencia atrial = 4 vezes o BPM ventricular';
    spnSimBPM.ShowHint := True;
    cboQuality.ItemIndex := Ord(FSimParams.Quality);
    chkPowerLine60Hz.Checked := FSimParams.PowerLine60Hz;
  finally
    FUpdatingSimControls := False;
  end;

  if (FCurrentSource <> nil) and not FCurrentSource.IsHardware then
  begin
    (FCurrentSource as TSimulatedECGSource).UpdateParameters(FSimParams);
    FDSP.Reset;
    InitBackBuffer;
    lblSourceDesc.Caption := 'Fonte: ' + FCurrentSource.GetDescription;
  end;
  UpdateGroundTruthUI;
end;

procedure TMainForm.spnSimBPMChange(Sender: TObject);
begin
  if FUpdatingSimControls then Exit;
  FSimParams.HeartRate := spnSimBPM.Value;
  if (FCurrentSource <> nil) and not FCurrentSource.IsHardware then
    (FCurrentSource as TSimulatedECGSource).UpdateParameters(FSimParams);
end;

procedure TMainForm.cboQualityChange(Sender: TObject);
begin
  if FUpdatingSimControls then Exit;
  case cboQuality.ItemIndex of
    0: // Excelente
    begin
      FSimParams.Quality := qlExcellent;
      FSimParams.NoiseLevel := 0.01;
      FSimParams.BaselineDrift := 0.02;
      FSimParams.EMGNoiseLevel := 0.0;
    end;
    1: // Boa
    begin
      FSimParams.Quality := qlGood;
      FSimParams.NoiseLevel := 0.05;
      FSimParams.BaselineDrift := 0.10;
      FSimParams.EMGNoiseLevel := 0.02;
    end;
    2: // Regular
    begin
      FSimParams.Quality := qlRegular;
      FSimParams.NoiseLevel := 0.15;
      FSimParams.BaselineDrift := 0.25;
      FSimParams.EMGNoiseLevel := 0.08;
    end;
    3: // Ruim
    begin
      FSimParams.Quality := qlPoor;
      FSimParams.NoiseLevel := 0.35;
      FSimParams.BaselineDrift := 0.50;
      FSimParams.EMGNoiseLevel := 0.20;
    end;
  end;

  if (FCurrentSource <> nil) and not FCurrentSource.IsHardware then
    (FCurrentSource as TSimulatedECGSource).UpdateParameters(FSimParams);
end;

procedure TMainForm.chkSimControlsChange(Sender: TObject);
begin
  if FUpdatingSimControls then Exit;
  FSimParams.PowerLine60Hz := chkPowerLine60Hz.Checked;
  if (FCurrentSource <> nil) and not FCurrentSource.IsHardware then
    (FCurrentSource as TSimulatedECGSource).UpdateParameters(FSimParams);
end;

procedure TMainForm.btnGenDatasetClick(Sender: TObject);
var
  TargetDir: String;
  TotalGenerated: Integer;
begin
  TargetDir := ExtractFilePath(ParamStr(0)) + '..' + PathDelim + 'datasets' + PathDelim + 'synthetic';
  if not DirectoryExists(TargetDir) then
    ForceDirectories(TargetDir);

  Screen.Cursor := crHourGlass;
  try
    TotalGenerated := TECGDatasetGenerator.GenerateBatch(TargetDir, 20, 10.0, 500.0);
    ShowMessage(Format('Dataset sintetico gerado com sucesso!' + sLineBreak +
                       'Total de arquivos gerados: %d exames (CSV + JSON)' + sLineBreak +
                       'Diretorio: %s', [TotalGenerated, TargetDir]));
  finally
    Screen.Cursor := crDefault;
  end;
end;

procedure TMainForm.RefreshPortsList;
var
  Ports: TStringList;
begin
  cboPortHw.Items.Clear;
  Ports := GetAvailableCOMPorts;
  try
    cboPortHw.Items.Assign(Ports);
    if cboPortHw.Items.Count > 0 then
      cboPortHw.ItemIndex := 0;
  finally
    Ports.Free;
  end;
end;

procedure TMainForm.btnRefreshPortsClick(Sender: TObject);
begin
  RefreshPortsList;
end;

procedure TMainForm.DrawGrid(ACanvas: TCanvas; AWidth, AHeight: Integer);
var
  X, Y: Integer;
begin
  ACanvas.Brush.Color := COLOR_BG;
  ACanvas.FillRect(0, 0, AWidth, AHeight);

  // Grade milimetrica medica (10x10 px)
  ACanvas.Pen.Color := COLOR_GRID_MINOR;
  ACanvas.Pen.Style := psSolid;
  ACanvas.Pen.Width := 1;

  X := 0;
  while X < AWidth do
  begin
    ACanvas.Line(X, 0, X, AHeight);
    Inc(X, 10);
  end;

  Y := 0;
  while Y < AHeight do
  begin
    ACanvas.Line(0, Y, AWidth, Y);
    Inc(Y, 10);
  end;

  // Grade principal (50x50 px)
  ACanvas.Pen.Color := COLOR_GRID_MAJOR;
  X := 0;
  while X < AWidth do
  begin
    ACanvas.Line(X, 0, X, AHeight);
    Inc(X, 50);
  end;

  Y := 0;
  while Y < AHeight do
  begin
    ACanvas.Line(0, Y, AWidth, Y);
    Inc(Y, 50);
  end;

  // Linha central de referencia
  ACanvas.Pen.Color := $00004D1A;
  ACanvas.Line(0, AHeight div 2, AWidth, AHeight div 2);
end;

procedure TMainForm.InitBackBuffer;
var
  W, H: Integer;
begin
  W := Max(100, PaintBoxECG.Width);
  H := Max(100, PaintBoxECG.Height);
  if (FBackBuffer.Width <> W) or (FBackBuffer.Height <> H) then
  begin
    FBackBuffer.SetSize(W, H);
    DrawGrid(FBackBuffer.Canvas, W, H);
    FXPos := 0; FHavePlot := False;
    FLastY := H div 2;
  end;
end;

procedure TMainForm.InitAnalysisBuffer;
var
  W, H: Integer;
begin
  W := Max(100, PaintBoxAnalysis.Width);
  H := Max(100, PaintBoxAnalysis.Height);
  FAnalysisBuffer.SetSize(W, H);
  DrawGrid(FAnalysisBuffer.Canvas, W, H);
  PaintBoxAnalysis.Invalidate;
end;

procedure TMainForm.PaintBoxECGPaint(Sender: TObject);
begin
  if (FBackBuffer <> nil) and (FBackBuffer.Width > 0) and (FBackBuffer.Height > 0) then
    PaintBoxECG.Canvas.Draw(0, 0, FBackBuffer);
end;

procedure TMainForm.PaintBoxECGResize(Sender: TObject);
begin
  if (PaintBoxECG.Width > 20) and (PaintBoxECG.Height > 20) then
  begin
    InitBackBuffer;
    PaintBoxECG.Invalidate;
  end;
end;

procedure TMainForm.PaintBoxAnalysisPaint(Sender: TObject);
begin
  if (FAnalysisBuffer <> nil) and (FAnalysisBuffer.Width > 0) and (FAnalysisBuffer.Height > 0) then
    PaintBoxAnalysis.Canvas.Draw(0, 0, FAnalysisBuffer);
end;

procedure TMainForm.PaintBoxAnalysisResize(Sender: TObject);
begin
  InitAnalysisBuffer;
  if FRecordedCount > 0 then
    DrawAnalysisWaveform;
end;

procedure TMainForm.btnConnectClick(Sender: TObject);
begin
  if (FCurrentSource <> nil) and FCurrentSource.IsRunning then
    StopAcquisition
  else
    StartAcquisition;
end;

procedure TMainForm.NotchChanged(Sender: TObject);
begin
  FDSP.EnableNotch := FNotchBox.Checked;
end;

function TMainForm.SelectedHighPassCutoff: Double;
begin
  Result := 0.5;
  if FHighPassBox = nil then Exit;
  case FHighPassBox.ItemIndex of
    1: Result := 1.0;
    2: Result := 2.0;
  end;
end;

procedure TMainForm.HighPassChanged(Sender: TObject);
begin
  FDSP.HighPassCutoffHz := SelectedHighPassCutoff;
  FHavePlot := False;
  DrawGrid(FBackBuffer.Canvas, FBackBuffer.Width, FBackBuffer.Height);
  PaintBoxECG.Invalidate;
  UpdateStatsUI;
end;

function TMainForm.DisplayValue(Value: Double; IsSimulated: Boolean): Double;
begin
  Result := Value;
  if not IsSimulated and (FInvertTraceBox <> nil) and FInvertTraceBox.Checked then
    Result := -Value;
end;

procedure TMainForm.InvertTraceLabelClick(Sender: TObject);
begin
  if FInvertTraceBox.Enabled then
    FInvertTraceBox.Checked := not FInvertTraceBox.Checked;
end;

procedure TMainForm.InvertTraceChanged(Sender: TObject);
begin
  // Display-only change: keep acquisition, filters, RR timing and stored data.
  FHavePlot := False;
  DrawGrid(FBackBuffer.Canvas, FBackBuffer.Width, FBackBuffer.Height);
  PaintBoxECG.Invalidate;
  if FRecordedCount > 0 then DrawAnalysisWaveform;
end;

procedure TMainForm.StartAcquisition;
var
  Port: String;
  Baud: Integer;
begin
  StopAcquisition;
  FDSP.Reset;

  if rbSourceHardware.Checked then
  begin
    Port := cboPortHw.Text;
    if Port = '' then
    begin
      ShowMessage('Selecione uma porta COM valida para conectar ao Arduino.');
      Exit;
    end;
    Baud := StrToIntDef(cboBaudHw.Text, 9600);
    FCurrentSource := TSerialECGSource.Create(Port, Baud);
    FreeAndNil(FDSP);
    // No hardware sample is processed until the receiver has measured its rate.
    FDSP := TECGProcessor.Create(500.0);
    FDSP.EnableNotch := FNotchBox.Checked;
  end
  else
  begin
    FCurrentSource := TSimulatedECGSource.Create(FSimParams);
    FreeAndNil(FDSP);
    FDSP := TECGProcessor.Create(500.0);
    FDSP.EnableNotch := FNotchBox.Checked;
  end;

  FDSP.HighPassCutoffHz := SelectedHighPassCutoff;
  FCurrentSource.Start;
  if not FCurrentSource.IsRunning then
  begin
    FCurrentSource := nil;
    ShowMessage('Nao foi possivel abrir a porta serial. Verifique a porta e outros programas.');
    Exit;
  end;
  FLastSampleTick := GetTickCount64;
  FHavePlot := False;
  DrawGrid(FBackBuffer.Canvas, FBackBuffer.Width, FBackBuffer.Height);
  TimerUI.Enabled := True;

  if rbSourceHardware.Checked then
  begin
    btnConnectHw.Caption := 'Desconectar Serial';
    btnConnectHw.Font.Color := clRed;
  end
  else
  begin
    btnStartSimulation.Caption := 'Parar Simulacao';
    btnStartSimulation.Font.Color := clRed;
  end;

  lblSourceDesc.Caption := 'Fonte: ' + FCurrentSource.GetDescription;
  if FCurrentSource.IsHardware then
      StatusBar1.Panels[0].Text := 'Calibrando taxa serial: aguarde 8 s de dados estaveis'
    else
      StatusBar1.Panels[0].Text := 'Simulacao: 500 Hz';
  StatusBar1.Panels[1].Text := FCurrentSource.GetDescription;
  UpdateGroundTruthUI;
end;

procedure TMainForm.StopAcquisition;
begin
  TimerUI.Enabled := False;
  if FIsRecording then
    StopRecording;

  if FCurrentSource <> nil then
  begin
    FCurrentSource.Stop;
    FCurrentSource := nil;
  end;

  btnConnectHw.Caption := 'Conectar ao Arduino AD8232';
  btnConnectHw.Font.Color := clBlack;
  btnStartSimulation.Caption := 'Iniciar Simulacao (500 Hz)';
  btnStartSimulation.Font.Color := clBlack;

  lblSourceDesc.Caption := 'Fonte: Ociosa';
  StatusBar1.Panels[0].Text := 'Status: Parado';
  StatusBar1.Panels[1].Text := 'Fonte: Nenhuma';
  UpdateStatsUI;
  UpdateGroundTruthUI;
end;

procedure TMainForm.DrawECGSample(const ASample: TECGSample; AIsPeak: Boolean);
var
  CenterY, TargetY, EraseWidth, EraseX, PreviousX: Integer;
begin
  CenterY := FBackBuffer.Height div 2;
  PreviousX := FXPos;
  if not FHavePlot or ASample.Discontinuity then
  begin
    FPlotOriginUS := ASample.TimestampUS;
    FLastPlotValid := False;
    FHavePlot := True; PreviousX := -1;
    DrawGrid(FBackBuffer.Canvas, FBackBuffer.Width, FBackBuffer.Height);
  end;
  // 250 pixels/s: each major 50-pixel square is 200 ms at every sample rate.
  FXPos := Trunc((ASample.TimestampUS-FPlotOriginUS) * 250.0 / 1000000.0) mod FBackBuffer.Width;

  if ASample.LeadOff or ASample.SignalInvalid then
    TargetY := CenterY
  else
  begin
    TargetY := CenterY - Round(DisplayValue(ASample.FilteredValue, ASample.IsSimulated) * FGain);
    TargetY := EnsureRange(TargetY, 5, FBackBuffer.Height - 5);
  end;

  EraseWidth := 25;
  EraseX := FXPos;
  FBackBuffer.Canvas.Brush.Color := COLOR_BG;
  FBackBuffer.Canvas.FillRect(EraseX, 0, EraseX + EraseWidth, FBackBuffer.Height);

  // Redesenha a grade na faixa apagada
  FBackBuffer.Canvas.Pen.Color := COLOR_GRID_MINOR;
  FBackBuffer.Canvas.Pen.Style := psSolid;
  FBackBuffer.Canvas.Pen.Width := 1;
  while (EraseX mod 10 <> 0) and (EraseX < FBackBuffer.Width) do Inc(EraseX);
  while EraseX < (FXPos + EraseWidth) do
  begin
    if EraseX < FBackBuffer.Width then
    begin
      if EraseX mod 50 = 0 then
        FBackBuffer.Canvas.Pen.Color := COLOR_GRID_MAJOR
      else
        FBackBuffer.Canvas.Pen.Color := COLOR_GRID_MINOR;
      FBackBuffer.Canvas.Line(EraseX, 0, EraseX, FBackBuffer.Height);
    end;
    Inc(EraseX, 10);
  end;

  // Invalid samples leave a gap instead of drawing saturation/filter transients.
  if ASample.SignalInvalid then
  begin
    FLastPlotValid := False;
    Exit;
  end;

  if ASample.LeadOff then
    FBackBuffer.Canvas.Pen.Color := COLOR_LEADS_OFF
  else
    FBackBuffer.Canvas.Pen.Color := COLOR_ECG_TRACE;

  FBackBuffer.Canvas.Pen.Width := 2;

  if FLastPlotValid and (PreviousX >= 0) and (FXPos >= PreviousX) then
    FBackBuffer.Canvas.Line(PreviousX, FLastY, FXPos, TargetY)
  else
    FBackBuffer.Canvas.Pixels[FXPos, TargetY] := COLOR_ECG_TRACE;

  if AIsPeak and not ASample.LeadOff then
  begin
    FBackBuffer.Canvas.Brush.Color := COLOR_PEAK_MARK;
    FBackBuffer.Canvas.Pen.Color := COLOR_PEAK_MARK;
    FBackBuffer.Canvas.Ellipse(FXPos - 3, TargetY - 3, FXPos + 4, TargetY + 4);
  end;

  FLastY := TargetY;
  FLastPlotValid := True;

end;

procedure TMainForm.TimerUITimer(Sender: TObject);
var
  SamplesBuffer: array[0..511] of TECGSample;
  Count, I: Integer;
  NowTick, ElapsedMs: QWord;
  ElapsedSec: Double;
  Pct: Integer;
  Rec: TECGRecord;
begin
  if FCurrentSource = nil then Exit;

  if FCurrentSource.IsHardware and (FCurrentSource.GetSampleRate = 0) then
  begin
    if FHavePlot then
    begin
      DrawGrid(FBackBuffer.Canvas, FBackBuffer.Width, FBackBuffer.Height);
      PaintBoxECG.Invalidate;
    end;
    FDSP.Reset; FHavePlot := False;
    if FIsRecording then FRecordedQualityOK := False;
  end;
  Count := FCurrentSource.ReadAllSamples(SamplesBuffer);
  if Count > 0 then
  begin
    FLastSampleTick := GetTickCount64;
    for I := 0 to Count - 1 do
    begin
      // Processa pelo pipeline unificado de DSP (Filtros passa-alta, passa-baixa, remocao 60Hz, deteccao QRS)
      if FCurrentSource.IsHardware and
         (Abs(FDSP.SampleRate-SamplesBuffer[I].SampleRateHz) > 0.001) then
      begin
        FreeAndNil(FDSP);
        FDSP := TECGProcessor.Create(SamplesBuffer[I].SampleRateHz);
        FDSP.HighPassCutoffHz := SelectedHighPassCutoff;
        FDSP.EnableNotch := FNotchBox.Checked;
        FHavePlot := False;
        if FIsRecording then FRecordedQualityOK := False;
      end;
      if SamplesBuffer[I].Discontinuity then FDSP.Reset;
      Rec := FDSP.ProcessSample(SamplesBuffer[I].RawValue, SamplesBuffer[I].TimestampUS div 1000, SamplesBuffer[I].LeadOff);
      // VF has no organized QRS. Do not display threshold crossings as R peaks.
      if SamplesBuffer[I].IsSimulated and (SamplesBuffer[I].ExpectedRhythm = 'VFIB') then
        Rec.IsPeak := False;
      SamplesBuffer[I].FilteredValue := Rec.FilteredValue;
      SamplesBuffer[I].IsPeak := Rec.IsPeak;
      SamplesBuffer[I].SignalInvalid := not FDSP.SignalValid;

      DrawECGSample(SamplesBuffer[I], Rec.IsPeak);
      Inc(FSamplesCount);

      // Grava no buffer de exame se estiver gravando
      if FIsRecording then
      begin
        if SamplesBuffer[I].SignalInvalid or SamplesBuffer[I].Discontinuity then
          FRecordedQualityOK := False;
        if FRecordedCount < Length(FRecordedSamples) then
        begin
          FRecordedSamples[FRecordedCount] := Rec.FilteredValue;
          Inc(FRecordedCount);
        end;
      end;
    end;

    // Salva lote de amostras no SQLite
    if FIsRecording and (FRecordedExamId > 0) then
      FDatabase.InsertSamplesBatch(FRecordedExamId, SamplesBuffer, Count);

    PaintBoxECG.Invalidate;
  end;

  if GetTickCount64-FLastSampleTick > 1000 then
  begin
    FDSP.Reset;
    if FIsRecording then FRecordedQualityOK := False;
  end;

  // Atualiza gravador e temporizador
  if FIsRecording then
  begin
    NowTick := GetTickCount64;
    ElapsedMs := NowTick - FRecordStartTick;
    ElapsedSec := ElapsedMs / 1000.0;
    Pct := Min(100, Round((ElapsedSec / 10.0) * 100.0));
    pbRecordProgress.Position := Pct;
    lblRecordStatus.Caption := Format('Gravando no SQLite: %.1fs / 10.0s (%d amostras)', [ElapsedSec, FRecordedCount]);

    // Finaliza apos 10 segundos, independentemente da taxa calibrada.
    if ElapsedSec >= 10.0 then
    begin
      StopRecording;
      ShowMessage(Format('Gravacao encerrada: %d amostras recebidas.', [FRecordedCount]) + sLineBreak +
                  'Avancando automaticamente para a Etapa 3 (Analise YOLO 1D).');
      PageControlMain.ActivePageIndex := 2;
      LoadExamToStage3(FRecordedExamId);
      Exit;
    end;
  end;

  NowTick := GetTickCount64;
  if (NowTick - FLastStatsTick) >= 200 then
  begin
    FLastStatsTick := NowTick;
    UpdateStatsUI;
    UpdateGroundTruthUI;
  end;
end;

procedure TMainForm.UpdateStatsUI;
var
  Stats: TECGStats;
begin
  Stats := FDSP.GetCurrentStats;
  if (FCurrentSource <> nil) and FCurrentSource.IsRunning then
  begin
    StatusBar1.Panels[1].Text := FCurrentSource.GetDescription;
    if FDSP.SignalValid then
      StatusBar1.Panels[0].Text := 'Grade: 200 ms / quadrado'
    else StatusBar1.Panels[0].Text := FDSP.SignalIssue;
    if FCurrentSource.IsHardware then
    begin
      if FCurrentSource.GetSampleRate = 0 then
      begin
        lblSourceDesc.Caption := 'Calibrando taxa serial...';
        lblBPMValue2.Caption := '--';
        lblBPMValue2.Font.Color := clYellow;
        lblHeartStatus2.Caption := 'Calibrando / confira eletrodos';
        Exit;
      end;
      lblSourceDesc.Caption := Format('Taxa estimada: %.2f Hz', [FCurrentSource.GetSampleRate]);
    end
    else lblSourceDesc.Caption := 'Simulacao: 500 Hz';
    if not FCurrentSource.IsHardware and (FSimParams.RhythmType = rtVentricularFibrillation) then
    begin
      lblBPMValue2.Caption := '--';
      lblHeartStatus2.Caption := 'FV simulada: sem QRS organizado';
      lblBPMValue2.Font.Color := clYellow;
      Exit;
    end;
    if Stats.BPM > 0 then
    begin
      lblBPMValue2.Caption := IntToStr(Stats.BPM);
      lblHeartStatus2.Caption := Stats.StatusText;
      lblBPMValue2.Font.Color := clLime;
    end
    else
    begin
      lblBPMValue2.Caption := '--';
      if GetTickCount64-FLastSampleTick>1000 then
        lblHeartStatus2.Caption := 'Sem dados: confira serial e firmware'
      else if not FDSP.SignalValid then
        lblHeartStatus2.Caption := FDSP.SignalIssue
      else lblHeartStatus2.Caption := 'Aguardando batimentos...';
      lblBPMValue2.Font.Color := clYellow;
    end;

  end
  else
  begin
    lblBPMValue2.Caption := '--';
    lblHeartStatus2.Caption := 'Monitor Parado';
    lblBPMValue2.Font.Color := clWhite;
    lblHeartStatus2.Font.Color := clYellow;
    lblSourceDesc.Font.Color := clWhite;
    StatusBar1.Panels[0].Text := 'Status: Parado';
  end;
end;

procedure TMainForm.UpdateGroundTruthUI;
var
  Stats: TECGStats;
  GenCode, DetCode: String;
  IsMatch: Boolean;
begin
  if (FCurrentSource = nil) or not FCurrentSource.IsRunning then
  begin
    if rbSourceSimulation.Checked then
    begin
      lblGTGenerated.Caption := 'Ritmo Configurado: ' + RhythmTypeToString(FSimParams.RhythmType);
      lblGTGenerated.Font.Color := clWhite;
      lblGTDetected.Caption := 'Aguardando Inicio da Simulacao...';
      lblGTDetected.Font.Color := clWhite;
      lblGTStatus.Caption := 'Status: Simulador em Pausa';
      lblGTStatus.Font.Color := clYellow;
    end
    else
    begin
      lblGTGenerated.Caption := 'Origem: Hardware Real (AD8232)';
      lblGTGenerated.Font.Color := clWhite;
      lblGTDetected.Caption := 'Serial Desconectada';
      lblGTDetected.Font.Color := clWhite;
      lblGTStatus.Caption := 'Status: Hardware Ocioso';
      lblGTStatus.Font.Color := clWhite;
    end;
    Exit;
  end;

  Stats := FDSP.GetCurrentStats;

  if not FCurrentSource.IsHardware then
  begin
    GenCode := RhythmTypeToCode(FSimParams.RhythmType);
    lblGTGenerated.Caption := Format('Ritmo Gerado: %s (%s)', [
      RhythmTypeToString(FSimParams.RhythmType), GenCode
    ]);
    lblGTGenerated.Font.Color := clWhite;

    if not (FSimParams.RhythmType in [rtNormal, rtSinusBradycardia, rtSinusTachycardia,
      rtAtrialFibrillation, rtPAC, rtPVC]) then
    begin
      lblGTDetected.Caption := 'Detector atual: classificacao deste ritmo nao implementada';
      lblGTDetected.Font.Color := clYellow;
      lblGTStatus.Caption := 'Simulacao didatica ativa - ritmo definido pelo gerador';
      lblGTStatus.Font.Color := clYellow;
      Exit;
    end;

    // Deteccao real baseada estritamente nas metricas fisicas do sinal captadas pelo DSP
    if Stats.BPM > 105 then
      DetCode := 'TACHY'
    else if (Stats.BPM < 55) and (Stats.BPM > 0) then
      DetCode := 'BRADY'
    else if Stats.RRStdDev > 130.0 then // Variabilidade caotica dos intervalos RR (Fibrilacao Atrial)
      DetCode := 'AFIB'
    else if (Stats.RRStdDev > 55.0) and (Stats.Amplitude > 380.0) then // Batimentos prematuros com QRS amplo e pausa compensatoria (PVC)
      DetCode := 'PVC'
    else if (Stats.RRStdDev > 40.0) then // Arritmia com batimentos prematuros (PAC)
      DetCode := 'PAC'
    else
      DetCode := 'N';

    lblGTDetected.Caption := Format('Detector DSP: %s | Ritmo Avaliado: %s (%d BPM)', [
      Stats.StatusText, DetCode, Stats.BPM
    ]);
    lblGTDetected.Font.Color := clWhite;

    IsMatch := (GenCode = DetCode) or ((GenCode = 'N') and (DetCode = 'N') and (Stats.BPM >= 55) and (Stats.BPM <= 105));
    if IsMatch then
    begin
      lblGTStatus.Caption := 'Resultado Ground Truth: CONCORDANTE [OK]';
      lblGTStatus.Font.Color := clLime;
    end
    else
    begin
      lblGTStatus.Caption := Format('Resultado Ground Truth: EM ANALISE (Gerado: %s | Detectado: %s)', [GenCode, DetCode]);
      lblGTStatus.Font.Color := clYellow;
    end;
  end
  else
  begin
    lblGTGenerated.Caption := 'Origem: Hardware Real AD8232 (Arduino)';
    lblGTDetected.Caption := Format('Ritmo: %s | FC: %d BPM', [Stats.StatusText, Stats.BPM]);
    lblGTStatus.Caption := 'Sinal Biometrico Humano em Tempo Real';
    lblGTStatus.Font.Color := clAqua;
  end;
end;

procedure TMainForm.btnRecordToggleClick(Sender: TObject);
begin
  if not FIsRecording then
    StartRecording
  else
    StopRecording;
end;

procedure TMainForm.StartRecording;
var
  PatientName: String;
begin
  if (FCurrentSource = nil) or not FCurrentSource.IsRunning then
    StartAcquisition;
  if (FCurrentSource=nil) or not FCurrentSource.IsRunning then Exit;
  if not FDSP.SignalValid or (FCurrentSource.GetSampleRate <= 0) then
  begin
    ShowMessage('Aguarde a calibracao serial e dois segundos de sinal continuo antes de gravar.');
    Exit;
  end;

  PatientName := Trim(edtPatient.Text);
  if PatientName = '' then PatientName := 'Paciente Anonimo';

  FRecordedRate := FCurrentSource.GetSampleRate;
  FRecordedExamId := FDatabase.StartExam(PatientName, FCurrentSource.GetDescription, FRecordedRate);
  FRecordedIsSimulated := not FCurrentSource.IsHardware;
  FRecordedRhythm := FSimParams.RhythmType;
  FRecordedCount := 0;
  FRecordStartTick := GetTickCount64;
  FRecordedQualityOK := True;
  FIsRecording := True;
  FHighPassBox.Enabled := False;

  btnRecordToggle.Caption := '[#] Parar Gravacao';
  btnRecordToggle.Font.Color := clMaroon;
  lblRecordStatus.Caption := 'Iniciando gravacao...';
  pbRecordProgress.Position := 0;
end;

procedure TMainForm.StopRecording;
var
  DurSec, AvgBPM: Double;
begin
  if not FIsRecording then Exit;
  FIsRecording := False;

  FHighPassBox.Enabled := True;

  DurSec := (GetTickCount64 - FRecordStartTick) / 1000.0;
  AvgBPM := FDSP.CurrentBPM;
  if not FRecordedQualityOK then AvgBPM := 0;
  if FRecordedIsSimulated and (FRecordedRhythm = rtVentricularFibrillation) then AvgBPM := 0;

  try
    FDatabase.FinishExam(FRecordedExamId, DurSec, AvgBPM);
  except
    on E: Exception do
      lblRecordStatus.Caption := 'Aviso ao salvar exame: ' + E.Message;
  end;

  btnRecordToggle.Caption := '[o] Iniciar Gravacao (10s)';
  btnRecordToggle.Font.Color := clRed;
  lblRecordStatus.Caption := Format('Gravado: Exame #%d salvo no SQLite (%.1fs)', [FRecordedExamId, DurSec]);
end;

procedure TMainForm.LoadExamToStage3(AExamId: Int64);
var
  Count: Integer;
begin
  if AExamId > 0 then
  begin
      FRecordedRate := FDatabase.GetExamSampleRate(AExamId);
      if FDatabase.LoadExamSamples(AExamId, FRecordedSamples, Count) then
        FRecordedCount := Count
      else
      begin
        FRecordedCount := 0;
        ShowMessage('Exame preservado no SQLite, mas sem janela valida para analise: houve perda de dados, eletrodo solto, saturacao ou qualidade nao avaliada.');
        Exit;
      end;
  end;

  lblExamInfo.Caption := Format('Exame #%d | Paciente: %s | Janela: %.1fs (%d amostras) | SQLite', [
    FRecordedExamId, edtPatient.Text, (FRecordedCount / FRecordedRate), FRecordedCount
  ]);

  btnRunYOLOClick(nil);
end;

procedure TMainForm.btnRunYOLOClick(Sender: TObject);
begin
  if (FRecordedCount>0) and not FRecordedQualityOK then
  begin
    ShowMessage('Gravacao com interrupcao ou sinal invalido. Repita a gravacao antes da analise.');
    Exit;
  end;
  if FRecordedCount < 100 then
  begin
    ShowMessage('Nenhum exame gravado para analise!' + sLineBreak +
                'Va para a Etapa 2, inicie a aquisicao e clique em "Iniciar Gravacao (10s)".');
    Exit;
  end;

  TYOLO1DDetector.FreeEventsList(FYOLOEvents);
  if FRecordedIsSimulated and not (FRecordedRhythm in [rtNormal, rtSinusBradycardia,
    rtSinusTachycardia, rtAtrialFibrillation, rtPAC, rtPVC]) then
  begin
    FillChar(FYOLOSummary, SizeOf(FYOLOSummary), 0);
    DrawAnalysisWaveform;
    PopulateGridEvents;
    lblTotalEventsVal.Caption := 'Simulacao: ' + RhythmTypeToCode(FRecordedRhythm);
    lblNormalEventsVal.Caption := 'Normais: nao avaliado';
    lblPVCEventsVal.Caption := 'PVC: nao avaliado';
    lblArrhythmiaVal.Caption := 'Classificacao deste ritmo ainda nao implementada';
    Exit;
  end;
  FYOLOEvents := TYOLO1DDetector.DetectEvents(FRecordedSamples, FRecordedCount, FRecordedRate);
  FYOLOSummary := TYOLO1DDetector.CalculateSummary(FYOLOEvents);

  DrawAnalysisWaveform;
  PopulateGridEvents;

  lblTotalEventsVal.Caption := 'Total de Batimentos: ' + IntToStr(FYOLOSummary.TotalEvents);
  lblNormalEventsVal.Caption := 'Normais (Classe N): ' + IntToStr(FYOLOSummary.NormalCount);
  lblPVCEventsVal.Caption := 'Ventriculares (PVC / V): ' + IntToStr(FYOLOSummary.PVCCount);
  lblArrhythmiaVal.Caption := Format('Carga Arritmica: %.1f%%', [FYOLOSummary.ArrhythmiaPct]);
end;

procedure TMainForm.btnRunPythonClick(Sender: TObject);
var
  AProcess: TProcess;
  PythonExe, ScriptPath, OutJsonPath, JsonStr, Diagnostico: String;
  JSONData: TJSONData;
  JSONObj: TJSONObject;
  EventsArr: TJSONArray;
  I: Integer;
  P: PYOLO1DEvent;
  EventObj: TJSONObject;
  CargaPct: Double;
begin
  if not FRecordedQualityOK then
  begin
    ShowMessage('Gravacao sem janela valida para analise. Repita a aquisicao.');
    Exit;
  end;
  // The external model still requires a uniform 500 Hz input.
  if Abs(FRecordedRate-500)>0.001 then
  begin
    ShowMessage('Analise Python requer 500 Hz. Use o detector Lazarus para este exame com taxa calibrada.');
    Exit;
  end;
  PythonExe := 'python';
  ScriptPath := ExtractFilePath(ParamStr(0)) + 'ai' + PathDelim + 'yolo1d' + PathDelim + 'predict.py';
  if not FileExists(ScriptPath) then
    ScriptPath := ExtractFilePath(ParamStr(0)) + '..' + PathDelim + 'ai' + PathDelim + 'yolo1d' + PathDelim + 'predict.py';
  OutJsonPath := ExtractFilePath(ParamStr(0)) + 'yolo_out.json';

  if not FileExists(ScriptPath) then
  begin
    ShowMessage('Script Python nao encontrado em: ' + ScriptPath);
    Exit;
  end;

  AProcess := TProcess.Create(nil);
  try
    AProcess.Executable := PythonExe;
    AProcess.Parameters.Add(ScriptPath);
    AProcess.Parameters.Add('--db');
    AProcess.Parameters.Add(FDatabase.DBPath);
    AProcess.Parameters.Add('--exam');
    AProcess.Parameters.Add(IntToStr(FRecordedExamId));
    AProcess.Parameters.Add('--out');
    AProcess.Parameters.Add(OutJsonPath);
    AProcess.Options := AProcess.Options + [poWaitOnExit, poNoConsole];
    AProcess.Execute;

    if FileExists(OutJsonPath) then
    begin
      with TStringList.Create do
      try
        LoadFromFile(OutJsonPath);
        JsonStr := Text;
      finally
        Free;
      end;

      JSONData := GetJSON(JsonStr);
      try
        if JSONData is TJSONObject then
        begin
          JSONObj := TJSONObject(JSONData);
          Diagnostico := JSONObj.Get('diagnostico', '');
          CargaPct := JSONObj.Get('carga_arritmica_pct', 0.0);

          EventsArr := JSONObj.Get('events', TJSONArray(nil));
          TYOLO1DDetector.FreeEventsList(FYOLOEvents);
          FYOLOEvents := TFPList.Create;

          if EventsArr <> nil then
          begin
            for I := 0 to EventsArr.Count - 1 do
            begin
              EventObj := EventsArr.Objects[I];
              New(P);
              P^.StartSec := EventObj.Get('start_s', 0.0);
              P^.EndSec := EventObj.Get('end_s', 0.0);
              P^.DurationMs := EventObj.Get('duration_ms', 0.0);
              P^.ClassId := EventObj.Get('class_id', 0);
              P^.ClassCode := EventObj.Get('class_code', 'N');
              P^.ClassName := EventObj.Get('class_name', 'Normal');
              P^.Confidence := EventObj.Get('confidence', 0.95);
              P^.Color := TYOLO1DDetector.HexToColor(EventObj.Get('color', '#00E676'));
              FYOLOEvents.Add(P);
            end;
          end;

          FYOLOSummary := TYOLO1DDetector.CalculateSummary(FYOLOEvents);
          FYOLOSummary.ArrhythmiaPct := CargaPct;

          DrawAnalysisWaveform;
          PopulateGridEvents;

          lblTotalEventsVal.Caption := 'Total de Batimentos: ' + IntToStr(FYOLOSummary.TotalEvents);
          lblNormalEventsVal.Caption := 'Normais (Classe N): ' + IntToStr(FYOLOSummary.NormalCount);
          lblPVCEventsVal.Caption := 'Ventriculares (PVC / V): ' + IntToStr(FYOLOSummary.PVCCount);
          lblArrhythmiaVal.Caption := Format('Carga Arritmica: %.1f%%', [CargaPct]);
          if Diagnostico <> '' then
            lblYOLONote.Caption := 'LAUDO IA (Fase 1 YOLO + Fase 2 Clinica):' + sLineBreak + Diagnostico;

          ShowMessage('Inferencia em 2 Fases (YOLO 1D + Clinica) concluida!' + sLineBreak + sLineBreak +
                      'Diagnostico: ' + Diagnostico + sLineBreak +
                      'Batimentos identificados: ' + IntToStr(FYOLOEvents.Count));
        end;
      finally
        JSONData.Free;
      end;
    end
    else
      ShowMessage('Erro: A inferencia Python nao gerou o arquivo de saida.');
  finally
    AProcess.Free;
  end;
end;

procedure TMainForm.DrawAnalysisWaveform;
var
  W, H, CenterY, I, X, Y, PrevX, PrevY: Integer;
  TotalDurationSec, SecPerPixel, SamplePerPixel: Double;
  P: PYOLO1DEvent;
  BoxX1, BoxX2, BoxTop, BoxBottom: Integer;
  BadgeText: String;
begin
  W := FAnalysisBuffer.Width;
  H := FAnalysisBuffer.Height;
  CenterY := H div 2;

  DrawGrid(FAnalysisBuffer.Canvas, W, H);
  if FRecordedCount < 10 then Exit;

  TotalDurationSec := FRecordedCount / FRecordedRate;
  if TotalDurationSec <= 0 then TotalDurationSec := 10.0;
  SecPerPixel := TotalDurationSec / W;
  SamplePerPixel := FRecordedCount / W;

  // 1. Bounding Boxes Temporais 1D do YOLO
  if FYOLOEvents <> nil then
  begin
    for I := 0 to FYOLOEvents.Count - 1 do
    begin
      P := PYOLO1DEvent(FYOLOEvents[I]);
      BoxX1 := Round(P^.StartSec / SecPerPixel);
      BoxX2 := Round(P^.EndSec / SecPerPixel);
      BoxTop := 28;
      BoxBottom := H - 24;

      // Caixa delimitadora 1D
      FAnalysisBuffer.Canvas.Brush.Color := P^.Color;
      FAnalysisBuffer.Canvas.Pen.Color := P^.Color;
      FAnalysisBuffer.Canvas.Pen.Width := 2;
      FAnalysisBuffer.Canvas.Rectangle(BoxX1, BoxTop, BoxX2, BoxBottom);

      // Etiqueta superior da Bounding Box (Classe + Confianca)
      BadgeText := Format('%s: %.0f%%', [P^.ClassCode, P^.Confidence * 100.0]);
      FAnalysisBuffer.Canvas.Brush.Color := P^.Color;
      FAnalysisBuffer.Canvas.Font.Color := clBlack;
      FAnalysisBuffer.Canvas.Font.Style := [fsBold];
      FAnalysisBuffer.Canvas.Font.Size := 9;
      FAnalysisBuffer.Canvas.TextOut(BoxX1 + 2, BoxTop + 4, BadgeText);
    end;
  end;

  // 2. Tracado de ECG completo
  FAnalysisBuffer.Canvas.Pen.Color := COLOR_ECG_TRACE;
  FAnalysisBuffer.Canvas.Pen.Width := 2;

  PrevX := 0;
  PrevY := CenterY - Round(DisplayValue(FRecordedSamples[0], FRecordedIsSimulated) * 0.4);

  for X := 1 to W - 1 do
  begin
    I := Min(FRecordedCount - 1, Round(X * SamplePerPixel));
    Y := CenterY - Round(DisplayValue(FRecordedSamples[I], FRecordedIsSimulated) * 0.4);
    Y := EnsureRange(Y, 10, H - 10);
    FAnalysisBuffer.Canvas.Line(PrevX, PrevY, X, Y);
    PrevX := X;
    PrevY := Y;
  end;

  // 3. Regua temporal inferior (0s a 10s)
  FAnalysisBuffer.Canvas.Pen.Color := clGray;
  FAnalysisBuffer.Canvas.Font.Color := clYellow;
  FAnalysisBuffer.Canvas.Font.Size := 8;
  for I := 0 to Round(TotalDurationSec) do
  begin
    X := Round((I / TotalDurationSec) * W);
    FAnalysisBuffer.Canvas.Line(X, H - 18, X, H);
    FAnalysisBuffer.Canvas.TextOut(X + 2, H - 16, IntToStr(I) + 's');
  end;

  PaintBoxAnalysis.Invalidate;
end;

procedure TMainForm.PopulateGridEvents;
var
  I: Integer;
  P: PYOLO1DEvent;
begin
  if FYOLOEvents = nil then
  begin
    GridEvents.RowCount := 1;
    Exit;
  end;

  GridEvents.RowCount := FYOLOEvents.Count + 1;
  for I := 0 to FYOLOEvents.Count - 1 do
  begin
    P := PYOLO1DEvent(FYOLOEvents[I]);
    GridEvents.Cells[0, I + 1] := IntToStr(I + 1);
    GridEvents.Cells[1, I + 1] := FormatFloat('0.000', P^.StartSec);
    GridEvents.Cells[2, I + 1] := FormatFloat('0.000', P^.EndSec);
    GridEvents.Cells[3, I + 1] := FormatFloat('0.0', P^.DurationMs);
    GridEvents.Cells[4, I + 1] := P^.ClassCode;
    GridEvents.Cells[5, I + 1] := P^.ClassName;
    GridEvents.Cells[6, I + 1] := FormatFloat('0.0%', P^.Confidence * 100.0);
  end;
end;

procedure TMainForm.btnExportAnalysisCSVClick(Sender: TObject);
var
  Lines: TStringList;
  I: Integer;
  P: PYOLO1DEvent;
begin
  if (FYOLOEvents = nil) or (FYOLOEvents.Count = 0) then
  begin
    ShowMessage('Nenhum evento disponivel para exportacao.');
    Exit;
  end;

  SaveDialog1.DefaultExt := 'csv';
  SaveDialog1.Filter := 'Arquivo CSV (*.csv)|*.csv|Todos os Arquivos (*.*)|*.*';
  SaveDialog1.FileName := 'yolo1d_events_' + FormatDateTime('yyyymmdd_hhnnss', Now) + '.csv';

  if SaveDialog1.Execute then
  begin
    Lines := TStringList.Create;
    try
      Lines.Add('#algoritmo=YOLO-1D-ECG');
      Lines.Add('#sample_rate=' + FloatToStr(FRecordedRate, DefaultFormatSettings));
      Lines.Add('id;start_s;end_s;duration_ms;class_code;class_name;confidence');
      for I := 0 to FYOLOEvents.Count - 1 do
      begin
        P := PYOLO1DEvent(FYOLOEvents[I]);
        Lines.Add(Format('%d;%.3f;%.3f;%.1f;%s;%s;%.3f', [
          I + 1, P^.StartSec, P^.EndSec, P^.DurationMs, P^.ClassCode, P^.ClassName, P^.Confidence
        ]));
      end;
      Lines.SaveToFile(SaveDialog1.FileName);
      ShowMessage('Eventos YOLO 1D exportados com sucesso para:' + sLineBreak + SaveDialog1.FileName);
    finally
      Lines.Free;
    end;
  end;
end;

end.
