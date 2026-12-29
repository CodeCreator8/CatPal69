unit Unit1;

{$mode objfpc}{$H+}

interface

uses
  Windows, Registry, ShellApi, Classes, SysUtils, Forms, Controls, Graphics, Dialogs, ExtCtrls, StdCtrls,
  FileUtil, LazUTF8, md5,
  uCEFChromium, uCEFWindowParent, uCEFInterfaces, uCEFTypes, uCEFConstants;

type
  TBrowserTab = class
    Title: String;
    Url: String;
    WinParent: TCEFWindowParent;
    Chromium: TChromium;
    NeedCreate: Boolean;
    IsClosing: Boolean;
    WarnedInsecure: Boolean;
  end;

  { TForm1 }

  TForm1 = class(TForm)
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
  private
    TabBarPanel, TopBar, UrlFrame, StatusBar, SideBar, SideDrawer, BrowserHost: TPanel;
    TabBarBox, LogoBox, LockBox: TPaintBox;
    NavBtnBack, NavBtnFwd, NavBtnRel, NavBtnHome, NavBtnTrans, NavBtnGo: TPaintBox;
    SideBtn0, SideBtn1, SideBtn2, SideBtn3: TPaintBox;
    UrlEdit: TEdit;
    StatusLbl, ShieldStatLbl, BlockedCountLbl, AiTitleLbl: TLabel;
    ChkWebShield: TCheckBox;
    BtnSetDefault: TButton;
    NotesMemo, BotOutput: TMemo;
    BotInput: TEdit;
    BtnBotSend, BtnBotWebSearch, BtnBotTranslate: TButton;

    ByteUserName, ByteTheme, ByteMemPath: String;
    ByteNotes, ByteCustomQ, ByteCustomA: TStringList;
    ByteGuessMode: Boolean;
    ByteSecretNum, ByteTries: Integer;

    Tabs: TList;
    ActiveTabIndex, HoverNavTag, HoverSideTag, ActiveDrawerTab: Integer;
    BlockedAdsCount, PendingBlockedCount: Integer;
    PendingStatusText, PendingWarnUrl, PendingDownloadFile, PendingCertUrl: String;
    IsSiteSafe, NeedSecurityWarn, NeedDownloadWarn, NeedCertWarn: Boolean;
    InitTimer, UiSyncTimer, ForceCloseTimer: TTimer;
    CanCloseFlag, ShieldEnabled: Boolean;
    function CurrentTab: TBrowserTab;
    function FindTabByBrowser(const browser: ICefBrowser): TBrowserTab;
    function IsDangerousUrl(const AUrl: String): Boolean;
    procedure UpdateSecurityLock(const AUrl: String);
    procedure SetAsDefaultBrowser;
    procedure AddNewTab(const AUrl: String);
    procedure SwitchToTab(Idx: Integer);
    procedure CloseTab(Idx: Integer);
    procedure TabBarBoxPaint(Sender: TObject);
    procedure TabBarBoxMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);

    procedure LogoBoxPaint(Sender: TObject);
    procedure LockBoxPaint(Sender: TObject);
    procedure LockBoxClick(Sender: TObject);
    procedure NavBtnPaint(Sender: TObject);
    procedure NavBtnMouseEnter(Sender: TObject);
    procedure NavBtnMouseLeave(Sender: TObject);
    procedure NavBtnClick(Sender: TObject);

    procedure SideBtnPaint(Sender: TObject);
    procedure SideBtnMouseEnter(Sender: TObject);
    procedure SideBtnMouseLeave(Sender: TObject);
    procedure SideBtnClick(Sender: TObject);
    procedure ToggleDrawer(TabIndex: Integer);
    procedure RunQuickScan;
    procedure ChkWebShieldClick(Sender: TObject);
    procedure BtnSetDefaultClick(Sender: TObject);

    procedure LoadByteMemory;
    procedure SaveByteMemory;
    procedure ApplyByteTheme;
    procedure ProcessByteQuery(const RawInput: String; ForceWeb: Boolean);
    procedure BotInputClick(Sender: TObject);
    procedure BotInputKeyPress(Sender: TObject; var Key: char);
    procedure BtnBotSendClick(Sender: TObject);
    procedure BtnBotWebSearchClick(Sender: TObject);
    procedure BtnBotTranslateClick(Sender: TObject);

    procedure InitTimerTimer(Sender: TObject);
    procedure UiSyncTimerTimer(Sender: TObject);
    procedure ForceCloseTimerTimer(Sender: TObject);
    procedure ChromiumAfterCreated(Sender: TObject; const browser: ICefBrowser);
    procedure ChromiumAddressChange(Sender: TObject; const browser: ICefBrowser; const frame: ICefFrame; const url: ustring);
    procedure ChromiumTitleChange(Sender: TObject; const browser: ICefBrowser; const title: ustring);
    procedure ChromiumBeforeClose(Sender: TObject; const browser: ICefBrowser);
    procedure ChromiumBeforeResourceLoad(Sender: TObject; const browser: ICefBrowser; const frame: ICefFrame;
      const request: ICefRequest; const callback: ICefCallback; out Result: TCefReturnValue);
    procedure ChromiumCertificateError(Sender: TObject; const browser: ICefBrowser; certError: TCefErrorCode;
      const requestUrl: ustring; const sslInfo: ICefSslInfo; const callback: ICefCallback; out Result: Boolean);
    procedure ChromiumBeforeDownload(Sender: TObject; const browser: ICefBrowser;
      const downloadItem: ICefDownloadItem; const suggestedName: ustring;
      const callback: ICefBeforeDownloadCallback);
    procedure ChromiumDownloadUpdated(Sender: TObject; const browser: ICefBrowser;
      const downloadItem: ICefDownloadItem; const callback: ICefDownloadItemCallback);

    procedure GoToAddress;
    procedure UrlEditKeyPress(Sender: TObject; var Key: char);
  public

  end;

var
  Form1: TForm1;

implementation

{$R *.lfm}
function TForm1.CurrentTab: TBrowserTab;
begin
  if (ActiveTabIndex >= 0) and (ActiveTabIndex < Tabs.Count) then
    Result := TBrowserTab(Tabs[ActiveTabIndex])
  else
    Result := nil;
end;

function TForm1.FindTabByBrowser(const browser: ICefBrowser): TBrowserTab;
var
  i: Integer;
  T: TBrowserTab;
begin
  Result := nil;
  if browser = nil then Exit;
  for i := 0 to Tabs.Count - 1 do
  begin
    T := TBrowserTab(Tabs[i]);
    if (T.Chromium <> nil) and (T.Chromium.BrowserId = browser.Identifier) then
    begin
      Result := T;
      Exit;
    end;
  end;
end;

function TForm1.IsDangerousUrl(const AUrl: String): Boolean;
var
  LowUrl: String;
begin
  LowUrl := LowerCase(Trim(AUrl));
  Result := (Pos('http://', LowUrl) = 1) or
            (Pos('phishing', LowUrl) > 0) or
            (Pos('malware', LowUrl) > 0) or
            (Pos('virus', LowUrl) > 0) or
            (Pos('crack', LowUrl) > 0) or
            (Pos('keygen', LowUrl) > 0);
end;

procedure TForm1.UpdateSecurityLock(const AUrl: String);
var
  LowUrl: String;
begin
  LowUrl := LowerCase(Trim(AUrl));
  if (LowUrl = '') or (Pos('about:', LowUrl) = 1) then
  begin
    IsSiteSafe := True;
  end
  else if IsDangerousUrl(LowUrl) or (Pos('https://', LowUrl) <> 1) then
  begin
    IsSiteSafe := False;
    PendingWarnUrl := AUrl;
    NeedSecurityWarn := True;
  end
  else
  begin
    IsSiteSafe := True;
  end;

  if LockBox <> nil then
    LockBox.Invalidate;
end;

procedure TForm1.SetAsDefaultBrowser;
var
  Reg: TRegistry;
  ExePath: String;
begin
  ExePath := ParamStr(0);
  Reg := TRegistry.Create;
  try
    Reg.RootKey := HKEY_CURRENT_USER;
    if Reg.OpenKey('\Software\Classes\CatPal69HTML\DefaultIcon', True) then
    begin
      Reg.WriteString('', '"' + ExePath + '",0');
      Reg.CloseKey;
    end;
    if Reg.OpenKey('\Software\Classes\CatPal69HTML\shell\open\command', True) then
    begin
      Reg.WriteString('', '"' + ExePath + '" "%1"');
      Reg.CloseKey;
    end;
    if Reg.OpenKey('\Software\RegisteredApplications', True) then
    begin
      Reg.WriteString('CatPal 69', 'Software\Clients\StartMenuInternet\CatPal69\Capabilities');
      Reg.CloseKey;
    end;
    if Reg.OpenKey('\Software\Clients\StartMenuInternet\CatPal69\Capabilities', True) then
    begin
      Reg.WriteString('ApplicationName', 'CatPal 69');
      Reg.WriteString('ApplicationDescription', 'Быстрый и защищённый браузер на Chromium 109');
      Reg.CloseKey;
    end;
    if Reg.OpenKey('\Software\Clients\StartMenuInternet\CatPal69\Capabilities\URLAssociations', True) then
    begin
      Reg.WriteString('http', 'CatPal69HTML');
      Reg.WriteString('https', 'CatPal69HTML');
      Reg.CloseKey;
    end;
  finally
    Reg.Free;
  end;

  ShellExecute(0, 'open', 'control.exe', '/name Microsoft.DefaultPrograms /page pageDefaultProgram', nil, SW_SHOWNORMAL);
  ShowMessage('CatPal 69 зарегистрирован в системе! Выберите "CatPal 69" в открывшемся окне программ по умолчанию.');
end;
procedure TForm1.AddNewTab(const AUrl: String);
var
  T: TBrowserTab;
  Idx: Integer;
begin
  T := TBrowserTab.Create;
  T.Title := 'Новая вкладка';
  T.Url := AUrl;
  T.NeedCreate := True;
  T.IsClosing := False;
  T.WarnedInsecure := False;

  T.WinParent := TCEFWindowParent.Create(Self);
  T.WinParent.Parent := BrowserHost;
  T.WinParent.Align := alClient;
  T.WinParent.Visible := False;

  T.Chromium := TChromium.Create(Self);
  T.Chromium.DefaultUrl := UTF8Decode(AUrl);
  T.Chromium.OnAfterCreated := @ChromiumAfterCreated;
  T.Chromium.OnAddressChange := @ChromiumAddressChange;
  T.Chromium.OnTitleChange := @ChromiumTitleChange;
  T.Chromium.OnBeforeClose := @ChromiumBeforeClose;
  T.Chromium.OnBeforeResourceLoad := @ChromiumBeforeResourceLoad;
  T.Chromium.OnCertificateError := @ChromiumCertificateError;
  T.Chromium.OnBeforeDownload := @ChromiumBeforeDownload;
  T.Chromium.OnDownloadUpdated := @ChromiumDownloadUpdated;

  Idx := Tabs.Add(T);
  SwitchToTab(Idx);
  if Visible then
  begin
    if T.Chromium.CreateBrowser(T.WinParent) then
      T.NeedCreate := False
    else
      InitTimer.Enabled := True;
  end;
end;

procedure TForm1.SwitchToTab(Idx: Integer);
var
  i: Integer;
  T: TBrowserTab;
begin
  if (Idx < 0) or (Idx >= Tabs.Count) then Exit;
  ActiveTabIndex := Idx;
  for i := 0 to Tabs.Count - 1 do
  begin
    T := TBrowserTab(Tabs[i]);
    T.WinParent.Visible := (i = Idx) and (not T.IsClosing);
    if i = Idx then
    begin
      UrlEdit.Text := T.Url;
      Caption := T.Title + ' — CatPal 69';
      UpdateSecurityLock(T.Url);
    end;
  end;
  TabBarBox.Invalidate;
end;

procedure TForm1.CloseTab(Idx: Integer);
var
  T: TBrowserTab;
begin
  if (Idx < 0) or (Idx >= Tabs.Count) then Exit;
  if Tabs.Count <= 1 then
  begin
    TBrowserTab(Tabs[0]).Chromium.LoadURL('https://ya.ru');
    Exit;
  end;
  T := TBrowserTab(Tabs[Idx]);
  if T.IsClosing then Exit;

  T.IsClosing := True;
  T.WinParent.Visible := False;
  Tabs.Delete(Idx);

  if ActiveTabIndex >= Tabs.Count then
    ActiveTabIndex := Tabs.Count - 1;
  SwitchToTab(ActiveTabIndex);

  T.Chromium.CloseBrowser(True);
end;

procedure TForm1.TabBarBoxPaint(Sender: TObject);
var
  i, x, TabW, PlusX: Integer;
  T: TBrowserTab;
  ShortTitle: String;
begin
  with TabBarBox.Canvas do
  begin
    Brush.Color := $002E2926;
    FillRect(0, 0, TabBarBox.Width, TabBarBox.Height);
    if Tabs.Count = 0 then Exit;

    TabW := (TabBarBox.Width - 46) div Tabs.Count;
    if TabW > 200 then TabW := 200;
    if TabW < 90 then TabW := 90;

    for i := 0 to Tabs.Count - 1 do
    begin
      x := 4 + i * (TabW + 3);
      T := TBrowserTab(Tabs[i]);
      if i = ActiveTabIndex then
      begin
        Brush.Color := $00F7F4F2;
        Pen.Color := $00F7F4F2;
        RoundRect(x, 4, x + TabW, TabBarBox.Height + 6, 10, 10);
        Font.Style := [fsBold];
        Font.Color := $001E1E1E;
      end
      else
      begin
        Brush.Color := $00423C38;
        Pen.Color := $00423C38;
        RoundRect(x, 6, x + TabW, TabBarBox.Height + 6, 10, 10);
        Font.Style := [];
        Font.Color := $00DCD6D2;
      end;
      Brush.Style := bsClear;
      Font.Name := 'Segoe UI';
      Font.Size := 8;
      ShortTitle := T.Title;
      if UTF8Length(ShortTitle) > 19 then
        ShortTitle := UTF8Copy(ShortTitle, 1, 17) + '..';
      TextOut(x + 10, 10, ShortTitle);
      TextOut(x + TabW - 16, 9, 'x');
    end;

    PlusX := 4 + Tabs.Count * (TabW + 3) + 6;
    Pen.Color := $00DCD6D2;
    Pen.Width := 2;
    MoveTo(PlusX + 8, 11); LineTo(PlusX + 8, 23);
    MoveTo(PlusX + 2, 17); LineTo(PlusX + 14, 17);
    Pen.Width := 1;
  end;
end;

procedure TForm1.TabBarBoxMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  i, tx, TabW, PlusX: Integer;
begin
  if Tabs.Count = 0 then Exit;
  TabW := (TabBarBox.Width - 46) div Tabs.Count;
  if TabW > 200 then TabW := 200;
  if TabW < 90 then TabW := 90;

  PlusX := 4 + Tabs.Count * (TabW + 3) + 6;
  if (X >= PlusX) and (X <= PlusX + 24) then
  begin
    AddNewTab('https://ya.ru');
    Exit;
  end;

  for i := 0 to Tabs.Count - 1 do
  begin
    tx := 4 + i * (TabW + 3);
    if (X >= tx) and (X <= tx + TabW) then
    begin
      if (Button = mbMiddle) or (X >= tx + TabW - 20) then
        CloseTab(i)
      else
        SwitchToTab(i);
      Break;
    end;
  end;
end;
procedure TForm1.LogoBoxPaint(Sender: TObject);
begin
  with LogoBox.Canvas do
  begin
    Brush.Color := $00F7F4F2;
    FillRect(0, 0, LogoBox.Width, LogoBox.Height);
    Brush.Color := $00E08820;
    Pen.Color := $00B06010;
    Ellipse(3, 3, 33, 33);
    Brush.Color := $001878FF;
    Pen.Color := $000050D0;
    Polygon([Point(8, 10), Point(11, 1), Point(15, 8)]);
    Polygon([Point(21, 8), Point(25, 1), Point(28, 10)]);
    Ellipse(7, 7, 29, 24);
    Pen.Width := 3;
    Arc(3, 9, 33, 35, 5, 22, 31, 24);
    Pen.Width := 1;
    Brush.Color := clWhite;
    Ellipse(12, 12, 16, 16);
    Ellipse(20, 12, 24, 16);
    Pixels[14, 14] := clBlack;
    Pixels[22, 14] := clBlack;
  end;
end;

procedure TForm1.LockBoxPaint(Sender: TObject);
var
  cx, cy: Integer;
begin
  cx := LockBox.Width div 2;
  cy := LockBox.Height div 2;
  with LockBox.Canvas do
  begin
    Brush.Color := clWhite;
    FillRect(0, 0, LockBox.Width, LockBox.Height);

    if IsSiteSafe then
    begin
      Pen.Color := $002E8B2E;
      Brush.Color := $003CB33C;
      Pen.Width := 2;
      Arc(cx - 4, cy - 8, cx + 4, cy, cx + 4, cy - 4, cx - 4, cy - 4);
      Pen.Width := 1;
      RoundRect(cx - 6, cy - 3, cx + 6, cy + 7, 2, 2);
      Pixels[cx, cy + 1] := clWhite;
      Pixels[cx, cy + 2] := clWhite;
    end
    else
    begin
      Pen.Color := $001818D8;
      Brush.Color := $002828F0;
      Pen.Width := 2;
      Arc(cx - 2, cy - 9, cx + 6, cy - 1, cx + 6, cy - 5, cx - 2, cy - 5);
      Pen.Width := 1;
      RoundRect(cx - 6, cy - 3, cx + 6, cy + 7, 2, 2);
      Font.Name := 'Segoe UI';
      Font.Size := 7;
      Font.Style := [fsBold];
      Font.Color := clWhite;
      Brush.Style := bsClear;
      TextOut(cx - 2, cy - 4, '!');
    end;
  end;
end;

procedure TForm1.LockBoxClick(Sender: TObject);
var
  T: TBrowserTab;
begin
  T := CurrentTab;
  if T = nil then Exit;
  if IsSiteSafe then
    ShowMessage('Подключение защищено (HTTPS).' + sLineBreak + 'Сайт: ' + T.Url)
  else
    MessageDlg('Небезопасное подключение!',
      'Внимание! Этот сайт использует незащищённый протокол HTTP или помечен как опасный.' + sLineBreak +
      'Не вводите здесь пароли и данные банковских карт!' + sLineBreak + 'Адрес: ' + T.Url,
      mtError, [mbOK], 0);
end;

procedure TForm1.NavBtnPaint(Sender: TObject);
var
  Btn: TPaintBox;
  cx, cy: Integer;
begin
  Btn := TPaintBox(Sender);
  cx := Btn.Width div 2;
  cy := Btn.Height div 2;
  with Btn.Canvas do
  begin
    if Btn.Tag = HoverNavTag then
    begin
      Brush.Color := $00E5DFDC;
      Pen.Color := $00D0C8C4;
      RoundRect(1, 1, Btn.Width - 1, Btn.Height - 1, 6, 6);
    end
    else
    begin
      Brush.Color := $00F7F4F2;
      FillRect(0, 0, Btn.Width, Btn.Height);
    end;

    Pen.Color := $00333333;
    Pen.Width := 2;
    case Btn.Tag of
      1: begin
           MoveTo(cx + 5, cy - 6); LineTo(cx - 4, cy); LineTo(cx + 5, cy + 6);
         end;
      2: begin
           MoveTo(cx - 5, cy - 6); LineTo(cx + 4, cy); LineTo(cx - 5, cy + 6);
         end;
      3: begin
           Arc(cx - 6, cy - 6, cx + 6, cy + 6, cx + 4, cy - 4, cx + 6, cy + 2);
           MoveTo(cx + 2, cy - 6); LineTo(cx + 6, cy - 4); LineTo(cx + 2, cy - 2);
         end;
      4: begin
           MoveTo(cx - 7, cy); LineTo(cx, cy - 7); LineTo(cx + 7, cy);
           MoveTo(cx - 5, cy - 1); LineTo(cx - 5, cy + 6); LineTo(cx + 5, cy + 6); LineTo(cx + 5, cy - 1);
         end;
      5: begin
           MoveTo(cx - 6, cy); LineTo(cx + 5, cy);
           MoveTo(cx + 1, cy - 4); LineTo(cx + 5, cy); LineTo(cx + 1, cy + 4);
         end;
      6: begin
           Pen.Width := 1;
           Font.Name := 'Segoe UI';
           Font.Size := 10;
           Font.Style := [fsBold];
           Font.Color := $00D46818;
           Brush.Style := bsClear;
           TextOut(cx - 5, cy - 8, 'G');
         end;
    end;
    Pen.Width := 1;
  end;
end;

procedure TForm1.NavBtnMouseEnter(Sender: TObject);
begin
  HoverNavTag := TPaintBox(Sender).Tag;
  TPaintBox(Sender).Invalidate;
end;

procedure TForm1.NavBtnMouseLeave(Sender: TObject);
begin
  HoverNavTag := 0;
  TPaintBox(Sender).Invalidate;
end;

procedure TForm1.NavBtnClick(Sender: TObject);
var
  T: TBrowserTab;
  TransUrl: String;
begin
  T := CurrentTab;
  if T = nil then Exit;
  case TPaintBox(Sender).Tag of
    1: if T.Chromium.CanGoBack then T.Chromium.GoBack;
    2: if T.Chromium.CanGoForward then T.Chromium.GoForward;
    3: T.Chromium.Reload;
    4: T.Chromium.LoadURL('https://ya.ru');
    5: GoToAddress;
    6: begin
         if (T.Url <> '') and (Pos('translate.google', T.Url) = 0) then
         begin
           TransUrl := 'https://google.com' + T.Url;
           T.Chromium.LoadURL(UTF8Decode(TransUrl));
           PendingStatusText := 'Перевод страницы через Google Переводчик...';
         end;
       end;
  end;
end;
procedure TForm1.SideBtnPaint(Sender: TObject);
var
  Btn: TPaintBox;
  Sym: String;
begin
  Btn := TPaintBox(Sender);
  with Btn.Canvas do
  begin
    if (Btn.Tag = ActiveDrawerTab) and SideDrawer.Visible then
      Brush.Color := $001878FF
    else if Btn.Tag = HoverSideTag then
      Brush.Color := $004A4440
    else
      Brush.Color := $002E2926;
    FillRect(0, 0, Btn.Width, Btn.Height);

    Font.Name := 'Segoe UI';
    Font.Size := 11;
    Font.Style := [fsBold];
    Font.Color := clWhite;
    Brush.Style := bsClear;
    case Btn.Tag of
      0: Sym := 'AI';
      1: Sym := 'SH';
      2: Sym := 'NT';
      3: Sym := '+';
    else
      Sym := '?';
    end;
    TextOut((Btn.Width - TextWidth(Sym)) div 2, (Btn.Height - TextHeight(Sym)) div 2, Sym);
  end;
end;

procedure TForm1.SideBtnMouseEnter(Sender: TObject);
begin
  HoverSideTag := TPaintBox(Sender).Tag;
  TPaintBox(Sender).Invalidate;
end;

procedure TForm1.SideBtnMouseLeave(Sender: TObject);
begin
  HoverSideTag := -1;
  TPaintBox(Sender).Invalidate;
end;

procedure TForm1.SideBtnClick(Sender: TObject);
var
  TagIdx: Integer;
begin
  TagIdx := TPaintBox(Sender).Tag;
  if TagIdx = 3 then
    AddNewTab('https://ya.ru')
  else
    ToggleDrawer(TagIdx);
end;

procedure TForm1.ToggleDrawer(TabIndex: Integer);
begin
  if SideDrawer.Visible and (ActiveDrawerTab = TabIndex) then
  begin
    SideDrawer.Visible := False;
  end
  else
  begin
    ActiveDrawerTab := TabIndex;
    SideDrawer.Visible := True;

    AiTitleLbl.Visible := (TabIndex = 0);
    BotOutput.Visible := (TabIndex = 0);
    BotInput.Visible := (TabIndex = 0);
    BtnBotSend.Visible := (TabIndex = 0);
    BtnBotWebSearch.Visible := (TabIndex = 0);
    BtnBotTranslate.Visible := (TabIndex = 0);

    ChkWebShield.Visible := (TabIndex = 1);
    ShieldStatLbl.Visible := (TabIndex = 1);
    BlockedCountLbl.Visible := (TabIndex = 1);
    BtnSetDefault.Visible := (TabIndex = 1);

    NotesMemo.Visible := (TabIndex = 2);

    if TabIndex = 0 then
    begin
      BotOutput.BringToFront;
      BotInput.BringToFront;
      BtnBotSend.BringToFront;
      BtnBotWebSearch.BringToFront;
      BtnBotTranslate.BringToFront;
    end;
  end;
  SideBtn0.Invalidate;
  SideBtn1.Invalidate;
  SideBtn2.Invalidate;
end;

procedure TForm1.RunQuickScan;
var
  T: TBrowserTab;
begin
  T := CurrentTab;
  if T = nil then Exit;
  if not IsSiteSafe then
    ShieldStatLbl.Caption := 'ОПАСНО: сайт без HTTPS!'
  else
    ShieldStatLbl.Caption := 'Защищено (HTTPS активен)';
end;

procedure TForm1.ChkWebShieldClick(Sender: TObject);
begin
  ShieldEnabled := ChkWebShield.Checked;
  if ShieldEnabled then
    ShieldStatLbl.Caption := 'Веб-щит: Включён'
  else
    ShieldStatLbl.Caption := 'Веб-щит: Отключён';
end;

procedure TForm1.BtnSetDefaultClick(Sender: TObject);
begin
  SetAsDefaultBrowser;
end;
procedure TForm1.LoadByteMemory;
var
  SL: TStringList;
  i: Integer;
  Line, KeyPart, ValPart: String;
begin
  ByteUserName := 'Друг';
  ByteTheme := 'light';
  if not FileExists(ByteMemPath) then Exit;
  SL := TStringList.Create;
  try
    SL.LoadFromFile(ByteMemPath);
    for i := 0 to SL.Count - 1 do
    begin
      Line := SL[i];
      if Pos('NAME=', Line) = 1 then
        ByteUserName := Copy(Line, 6, MaxInt)
      else if Pos('THEME=', Line) = 1 then
        ByteTheme := Copy(Line, 7, MaxInt)
      else if Pos('QA=', Line) = 1 then
      begin
        Line := Copy(Line, 4, MaxInt);
        if Pos('|', Line) > 0 then
        begin
          KeyPart := Copy(Line, 1, Pos('|', Line) - 1);
          ValPart := Copy(Line, Pos('|', Line) + 1, MaxInt);
          ByteCustomQ.Add(KeyPart);
          ByteCustomA.Add(ValPart);
        end;
      end;
    end;
  finally
    SL.Free;
  end;
end;

procedure TForm1.SaveByteMemory;
var
  SL: TStringList;
  i: Integer;
begin
  SL := TStringList.Create;
  try
    SL.Add('NAME=' + ByteUserName);
    SL.Add('THEME=' + ByteTheme);
    for i := 0 to ByteCustomQ.Count - 1 do
      SL.Add('QA=' + ByteCustomQ[i] + '|' + ByteCustomA[i]);
    SL.SaveToFile(ByteMemPath);
  finally
    SL.Free;
  end;
end;

procedure TForm1.ApplyByteTheme;
begin
  if ByteTheme = 'dark' then
  begin
    SideDrawer.Color := $00252220;
    BotOutput.Color := $001E1C1A;
    BotOutput.Font.Color := clWhite;
    BotInput.Color := $0033302E;
    BotInput.Font.Color := clWhite;
    NotesMemo.Color := $001E1C1A;
    NotesMemo.Font.Color := clWhite;
  end
  else
  begin
    SideDrawer.Color := $00F7F4F2;
    BotOutput.Color := clWhite;
    BotOutput.Font.Color := clBlack;
    BotInput.Color := clWhite;
    BotInput.Font.Color := clBlack;
    NotesMemo.Color := clWhite;
    NotesMemo.Font.Color := clBlack;
  end;
end;

procedure TForm1.ProcessByteQuery(const RawInput: String; ForceWeb: Boolean);
var
  Q, LowQ, Answer: String;
  i, GuessNum: Integer;
begin
  Q := Trim(RawInput);
  if (Q = '') or (Q = 'Спроси Byte...') then Exit;
  LowQ := UTF8LowerCase(Q);
  BotOutput.Lines.Add('Вы: ' + Q);

  if ForceWeb then
  begin
    AddNewTab('https://google.com' + StringReplace(Q, ' ', '+', [rfReplaceAll]));
    BotOutput.Lines.Add('Byte: Ищу в Google...');
    Exit;
  end;

  if ByteGuessMode then
  begin
    GuessNum := StrToIntDef(Q, -1);
    Inc(ByteTries);
    if GuessNum = ByteSecretNum then
    begin
      BotOutput.Lines.Add('Byte: Угадал за ' + IntToStr(ByteTries) + ' попыток!');
      ByteGuessMode := False;
    end
    else if GuessNum < ByteSecretNum then
      BotOutput.Lines.Add('Byte: Моё число больше.')
    else
      BotOutput.Lines.Add('Byte: Моё число меньше.');
    Exit;
  end;

  if Pos('меня зовут ', LowQ) = 1 then
  begin
    ByteUserName := Trim(Copy(Q, Length('меня зовут ') + 1, MaxInt));
    SaveByteMemory;
    BotOutput.Lines.Add('Byte: Приятно познакомиться, ' + ByteUserName + '!');
    Exit;
  end;

  if Pos('тёмная тема', LowQ) > 0 then
  begin
    ByteTheme := 'dark';
    ApplyByteTheme;
    SaveByteMemory;
    BotOutput.Lines.Add('Byte: Включил тёмную тему панели.');
    Exit;
  end;

  if Pos('светлая тема', LowQ) > 0 then
  begin
    ByteTheme := 'light';
    ApplyByteTheme;
    SaveByteMemory;
    BotOutput.Lines.Add('Byte: Включил светлую тему панели.');
    Exit;
  end;

  if Pos('игра', LowQ) > 0 then
  begin
    Randomize;
    ByteSecretNum := Random(100) + 1;
    ByteTries := 0;
    ByteGuessMode := True;
    BotOutput.Lines.Add('Byte: Я загадал число от 1 до 100. Попробуй угадать!');
    Exit;
  end;

  for i := 0 to ByteCustomQ.Count - 1 do
  begin
    if UTF8LowerCase(ByteCustomQ[i]) = LowQ then
    begin
      BotOutput.Lines.Add('Byte: ' + ByteCustomA[i]);
      Exit;
    end;
  end;

  Answer := 'Привет, ' + ByteUserName + '! Напиши "игра", "тёмная тема" или нажми поиск.';
  BotOutput.Lines.Add('Byte: ' + Answer);
end;

procedure TForm1.BotInputClick(Sender: TObject);
begin
  if BotInput.Text = 'Спроси Byte...' then
    BotInput.Text := '';
end;

procedure TForm1.BotInputKeyPress(Sender: TObject; var Key: char);
begin
  if Key = #13 then
  begin
    Key := #0;
    BtnBotSendClick(nil);
  end;
end;

procedure TForm1.BtnBotSendClick(Sender: TObject);
begin
  ProcessByteQuery(BotInput.Text, False);
  BotInput.Text := '';
end;

procedure TForm1.BtnBotWebSearchClick(Sender: TObject);
begin
  ProcessByteQuery(BotInput.Text, True);
  BotInput.Text := '';
end;

procedure TForm1.BtnBotTranslateClick(Sender: TObject);
var
  T: TBrowserTab;
begin
  T := CurrentTab;
  if (T <> nil) and (T.Url <> '') and (Pos('translate.google', T.Url) = 0) then
    T.Chromium.LoadURL(UTF8Decode('https://google.com' + T.Url));
end;
procedure TForm1.FormCreate(Sender: TObject);
begin
  Width := 1180;
  Height := 760;
  Position := poScreenCenter;
  Caption := 'CatPal 69';

  Tabs := TList.Create;
  ByteNotes := TStringList.Create;
  ByteCustomQ := TStringList.Create;
  ByteCustomA := TStringList.Create;
  ByteMemPath := ExtractFilePath(ParamStr(0)) + 'byte_memory.dat';

  ActiveTabIndex := -1;
  HoverNavTag := 0;
  HoverSideTag := -1;
  ActiveDrawerTab := 0;
  BlockedAdsCount := 0;
  PendingBlockedCount := 0;
  PendingStatusText := '';
  PendingWarnUrl := '';
  PendingDownloadFile := '';
  PendingCertUrl := '';
  IsSiteSafe := True;
  NeedSecurityWarn := False;
  NeedDownloadWarn := False;
  NeedCertWarn := False;
  CanCloseFlag := False;
  ShieldEnabled := True;

  TabBarPanel := TPanel.Create(Self);
  TabBarPanel.Parent := Self;
  TabBarPanel.Align := alTop;
  TabBarPanel.Height := 34;
  TabBarPanel.BevelOuter := bvNone;

  TabBarBox := TPaintBox.Create(Self);
  TabBarBox.Parent := TabBarPanel;
  TabBarBox.Align := alClient;
  TabBarBox.OnPaint := @TabBarBoxPaint;
  TabBarBox.OnMouseUp := @TabBarBoxMouseUp;

  TopBar := TPanel.Create(Self);
  TopBar.Parent := Self;
  TopBar.Align := alTop;
  TopBar.Height := 42;
  TopBar.Color := $00F7F4F2;
  TopBar.BevelOuter := bvNone;

  LogoBox := TPaintBox.Create(Self);
  LogoBox.Parent := TopBar;
  LogoBox.SetBounds(6, 3, 36, 36);
  LogoBox.OnPaint := @LogoBoxPaint;

  NavBtnBack := TPaintBox.Create(Self);
  NavBtnBack.Parent := TopBar;
  NavBtnBack.SetBounds(48, 6, 30, 30);
  NavBtnBack.Tag := 1;
  NavBtnBack.OnPaint := @NavBtnPaint;
  NavBtnBack.OnMouseEnter := @NavBtnMouseEnter;
  NavBtnBack.OnMouseLeave := @NavBtnMouseLeave;
  NavBtnBack.OnClick := @NavBtnClick;

  NavBtnFwd := TPaintBox.Create(Self);
  NavBtnFwd.Parent := TopBar;
  NavBtnFwd.SetBounds(82, 6, 30, 30);
  NavBtnFwd.Tag := 2;
  NavBtnFwd.OnPaint := @NavBtnPaint;
  NavBtnFwd.OnMouseEnter := @NavBtnMouseEnter;
  NavBtnFwd.OnMouseLeave := @NavBtnMouseLeave;
  NavBtnFwd.OnClick := @NavBtnClick;

  NavBtnRel := TPaintBox.Create(Self);
  NavBtnRel.Parent := TopBar;
  NavBtnRel.SetBounds(116, 6, 30, 30);
  NavBtnRel.Tag := 3;
  NavBtnRel.OnPaint := @NavBtnPaint;
  NavBtnRel.OnMouseEnter := @NavBtnMouseEnter;
  NavBtnRel.OnMouseLeave := @NavBtnMouseLeave;
  NavBtnRel.OnClick := @NavBtnClick;

  NavBtnHome := TPaintBox.Create(Self);
  NavBtnHome.Parent := TopBar;
  NavBtnHome.SetBounds(150, 6, 30, 30);
  NavBtnHome.Tag := 4;
  NavBtnHome.OnPaint := @NavBtnPaint;
  NavBtnHome.OnMouseEnter := @NavBtnMouseEnter;
  NavBtnHome.OnMouseLeave := @NavBtnMouseLeave;
  NavBtnHome.OnClick := @NavBtnClick;

  NavBtnGo := TPaintBox.Create(Self);
  NavBtnGo.Parent := TopBar;
  NavBtnGo.Align := alRight;
  NavBtnGo.Width := 34;
  NavBtnGo.Tag := 5;
  NavBtnGo.OnPaint := @NavBtnPaint;
  NavBtnGo.OnMouseEnter := @NavBtnMouseEnter;
  NavBtnGo.OnMouseLeave := @NavBtnMouseLeave;
  NavBtnGo.OnClick := @NavBtnClick;

  NavBtnTrans := TPaintBox.Create(Self);
  NavBtnTrans.Parent := TopBar;
  NavBtnTrans.Align := alRight;
  NavBtnTrans.Width := 34;
  NavBtnTrans.Tag := 6;
  NavBtnTrans.Hint := 'Перевести страницу (Google Переводчик)';
  NavBtnTrans.ShowHint := True;
  NavBtnTrans.OnPaint := @NavBtnPaint;
  NavBtnTrans.OnMouseEnter := @NavBtnMouseEnter;
  NavBtnTrans.OnMouseLeave := @NavBtnMouseLeave;
  NavBtnTrans.OnClick := @NavBtnClick;

  UrlFrame := TPanel.Create(Self);
  UrlFrame.Parent := TopBar;
  UrlFrame.Left := 188;
  UrlFrame.Top := 6;
  UrlFrame.Width := TopBar.Width - 264;
  UrlFrame.Height := 30;
  UrlFrame.Anchors := [akLeft, akTop, akRight];
  UrlFrame.Color := clWhite;
  UrlFrame.BevelOuter := bvLowered;

  LockBox := TPaintBox.Create(Self);
  LockBox.Parent := UrlFrame;
  LockBox.Align := alLeft;
  LockBox.Width := 26;
  LockBox.Cursor := crHandPoint;
  LockBox.OnPaint := @LockBoxPaint;
  LockBox.OnClick := @LockBoxClick;

  UrlEdit := TEdit.Create(Self);
  UrlEdit.Parent := UrlFrame;
  UrlEdit.Align := alClient;
  UrlEdit.BorderStyle := bsNone;
  UrlEdit.Font.Name := 'Segoe UI';
  UrlEdit.Font.Size := 10;
  UrlEdit.OnKeyPress := @UrlEditKeyPress;
  StatusBar := TPanel.Create(Self);
  StatusBar.Parent := Self;
  StatusBar.Align := alBottom;
  StatusBar.Height := 22;
  StatusBar.Color := $00ECE8E6;
  StatusBar.BevelOuter := bvNone;

  StatusLbl := TLabel.Create(Self);
  StatusLbl.Parent := StatusBar;
  StatusLbl.Left := 8;
  StatusLbl.Top := 3;
  StatusLbl.Caption := 'CatPal 69 готов к работе';

  SideBar := TPanel.Create(Self);
  SideBar.Parent := Self;
  SideBar.Align := alLeft;
  SideBar.Width := 42;
  SideBar.Color := $002E2926;
  SideBar.BevelOuter := bvNone;

  SideBtn0 := TPaintBox.Create(Self);
  SideBtn0.Parent := SideBar;
  SideBtn0.SetBounds(0, 8, 42, 42);
  SideBtn0.Tag := 0;
  SideBtn0.OnPaint := @SideBtnPaint;
  SideBtn0.OnMouseEnter := @SideBtnMouseEnter;
  SideBtn0.OnMouseLeave := @SideBtnMouseLeave;
  SideBtn0.OnClick := @SideBtnClick;

  SideBtn1 := TPaintBox.Create(Self);
  SideBtn1.Parent := SideBar;
  SideBtn1.SetBounds(0, 54, 42, 42);
  SideBtn1.Tag := 1;
  SideBtn1.OnPaint := @SideBtnPaint;
  SideBtn1.OnMouseEnter := @SideBtnMouseEnter;
  SideBtn1.OnMouseLeave := @SideBtnMouseLeave;
  SideBtn1.OnClick := @SideBtnClick;

  SideBtn2 := TPaintBox.Create(Self);
  SideBtn2.Parent := SideBar;
  SideBtn2.SetBounds(0, 100, 42, 42);
  SideBtn2.Tag := 2;
  SideBtn2.OnPaint := @SideBtnPaint;
  SideBtn2.OnMouseEnter := @SideBtnMouseEnter;
  SideBtn2.OnMouseLeave := @SideBtnMouseLeave;
  SideBtn2.OnClick := @SideBtnClick;

  SideBtn3 := TPaintBox.Create(Self);
  SideBtn3.Parent := SideBar;
  SideBtn3.SetBounds(0, 146, 42, 42);
  SideBtn3.Tag := 3;
  SideBtn3.OnPaint := @SideBtnPaint;
  SideBtn3.OnMouseEnter := @SideBtnMouseEnter;
  SideBtn3.OnMouseLeave := @SideBtnMouseLeave;
  SideBtn3.OnClick := @SideBtnClick;

  SideDrawer := TPanel.Create(Self);
  SideDrawer.Parent := Self;
  SideDrawer.Align := alLeft;
  SideDrawer.Width := 270;
  SideDrawer.Visible := False;
  SideDrawer.BevelOuter := bvLowered;

  AiTitleLbl := TLabel.Create(Self);
  AiTitleLbl.Parent := SideDrawer;
  AiTitleLbl.SetBounds(10, 10, 240, 20);
  AiTitleLbl.Font.Style := [fsBold];
  AiTitleLbl.Caption := 'Ассистент Byte — CatPal AI';

  BotOutput := TMemo.Create(Self);
  BotOutput.Parent := SideDrawer;
  BotOutput.SetBounds(10, 36, 250, 480);
  BotOutput.Anchors := [akLeft, akTop, akRight, akBottom];
  BotOutput.ReadOnly := True;
  BotOutput.ScrollBars := ssVertical;

  BotInput := TEdit.Create(Self);
  BotInput.Parent := SideDrawer;
  BotInput.SetBounds(10, 524, 250, 26);
  BotInput.Anchors := [akLeft, akRight, akBottom];
  BotInput.Text := 'Спроси Byte...';
  BotInput.OnClick := @BotInputClick;
  BotInput.OnKeyPress := @BotInputKeyPress;

  BtnBotSend := TButton.Create(Self);
  BtnBotSend.Parent := SideDrawer;
  BtnBotSend.SetBounds(10, 556, 80, 28);
  BtnBotSend.Anchors := [akLeft, akBottom];
  BtnBotSend.Caption := 'Сказать';
  BtnBotSend.OnClick := @BtnBotSendClick;

  BtnBotWebSearch := TButton.Create(Self);
  BtnBotWebSearch.Parent := SideDrawer;
  BtnBotWebSearch.SetBounds(95, 556, 80, 28);
  BtnBotWebSearch.Anchors := [akLeft, akBottom];
  BtnBotWebSearch.Caption := 'В сеть';
  BtnBotWebSearch.OnClick := @BtnBotWebSearchClick;

  BtnBotTranslate := TButton.Create(Self);
  BtnBotTranslate.Parent := SideDrawer;
  BtnBotTranslate.SetBounds(180, 556, 80, 28);
  BtnBotTranslate.Anchors := [akLeft, akBottom];
  BtnBotTranslate.Caption := 'Перевод';
  BtnBotTranslate.OnClick := @BtnBotTranslateClick;

  ChkWebShield := TCheckBox.Create(Self);
  ChkWebShield.Parent := SideDrawer;
  ChkWebShield.SetBounds(12, 16, 230, 24);
  ChkWebShield.Caption := 'Веб-щит и блокировка трекеров';
  ChkWebShield.Checked := True;
  ChkWebShield.OnClick := @ChkWebShieldClick;

  ShieldStatLbl := TLabel.Create(Self);
  ShieldStatLbl.Parent := SideDrawer;
  ShieldStatLbl.SetBounds(12, 48, 240, 20);
  ShieldStatLbl.Caption := 'Веб-щит: Включён';

  BlockedCountLbl := TLabel.Create(Self);
  BlockedCountLbl.Parent := SideDrawer;
  BlockedCountLbl.SetBounds(12, 74, 240, 20);
  BlockedCountLbl.Caption := 'Заблокировано угроз/рекламы: 0';

  BtnSetDefault := TButton.Create(Self);
  BtnSetDefault.Parent := SideDrawer;
  BtnSetDefault.SetBounds(12, 110, 240, 32);
  BtnSetDefault.Caption := 'Сделать браузером по умолчанию';
  BtnSetDefault.OnClick := @BtnSetDefaultClick;

  NotesMemo := TMemo.Create(Self);
  NotesMemo.Parent := SideDrawer;
  NotesMemo.SetBounds(10, 10, 250, 570);
  NotesMemo.Anchors := [akLeft, akTop, akRight, akBottom];
  NotesMemo.ScrollBars := ssVertical;
  NotesMemo.Visible := False;

  BrowserHost := TPanel.Create(Self);
  BrowserHost.Parent := Self;
  BrowserHost.Align := alClient;
  BrowserHost.BevelOuter := bvNone;

  InitTimer := TTimer.Create(Self);
  InitTimer.Interval := 150;
  InitTimer.Enabled := False;
  InitTimer.OnTimer := @InitTimerTimer;

  UiSyncTimer := TTimer.Create(Self);
  UiSyncTimer.Interval := 250;
  UiSyncTimer.Enabled := True;
  UiSyncTimer.OnTimer := @UiSyncTimerTimer;

  ForceCloseTimer := TTimer.Create(Self);
  ForceCloseTimer.Interval := 1500;
  ForceCloseTimer.Enabled := False;
  ForceCloseTimer.OnTimer := @ForceCloseTimerTimer;

  LoadByteMemory;
  ApplyByteTheme;
  AddNewTab('https://ya.ru');
end;

procedure TForm1.FormDestroy(Sender: TObject);
begin
  ByteNotes.Free;
  ByteCustomQ.Free;
  ByteCustomA.Free;
  Tabs.Free;
end;
procedure TForm1.FormShow(Sender: TObject);
var
  i: Integer;
  T: TBrowserTab;
begin
  for i := 0 to Tabs.Count - 1 do
  begin
    T := TBrowserTab(Tabs[i]);
    if T.NeedCreate then
    begin
      if T.Chromium.CreateBrowser(T.WinParent) then
        T.NeedCreate := False
      else
        InitTimer.Enabled := True;
    end;
  end;
end;

procedure TForm1.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
var
  i: Integer;
  T: TBrowserTab;
begin
  if CanCloseFlag or (Tabs.Count = 0) then
  begin
    CanClose := True;
    Exit;
  end;

  CanClose := False;
  for i := Tabs.Count - 1 downto 0 do
  begin
    T := TBrowserTab(Tabs[i]);
    if not T.IsClosing then
    begin
      T.IsClosing := True;
      T.Chromium.CloseBrowser(True);
    end;
  end;
  ForceCloseTimer.Enabled := True;
end;

procedure TForm1.InitTimerTimer(Sender: TObject);
var
  i: Integer;
  T: TBrowserTab;
  AllCreated: Boolean;
begin
  AllCreated := True;
  for i := 0 to Tabs.Count - 1 do
  begin
    T := TBrowserTab(Tabs[i]);
    if T.NeedCreate then
    begin
      if T.Chromium.CreateBrowser(T.WinParent) then
        T.NeedCreate := False
      else
        AllCreated := False;
    end;
  end;
  if AllCreated then
    InitTimer.Enabled := False;
end;

procedure TForm1.UiSyncTimerTimer(Sender: TObject);
var
  T: TBrowserTab;
  WarnUrl, BlockedFile, BadCertUrl: String;
begin
  if PendingBlockedCount <> BlockedAdsCount then
  begin
    BlockedAdsCount := PendingBlockedCount;
    BlockedCountLbl.Caption := 'Заблокировано угроз/рекламы: ' + IntToStr(BlockedAdsCount);
  end;

  if PendingStatusText <> '' then
  begin
    StatusLbl.Caption := PendingStatusText;
    PendingStatusText := '';
  end;

  if NeedDownloadWarn then
  begin
    NeedDownloadWarn := False;
    BlockedFile := PendingDownloadFile;
    MessageDlg('Веб-щит CatPal 69 — Загрузка заблокирована',
      'Файл "' + BlockedFile + '" является исполняемым (.exe/.bat/.scr/.vbs) и может содержать вирусы.' + sLineBreak +
      'Загрузка была автоматически остановлена Веб-щитом для защиты вашего ПК.',
      mtWarning, [mbOK], 0);
  end;

  if NeedCertWarn then
  begin
    NeedCertWarn := False;
    BadCertUrl := PendingCertUrl;
    MessageDlg('Предупреждение безопасности CatPal 69',
      'Сертификат безопасности сайта ' + BadCertUrl + ' недействителен или устарел.' + sLineBreak +
      'Загрузка страницы остановлена для защиты ваших данных.',
      mtWarning, [mbOK], 0);
  end;

  if NeedSecurityWarn then
  begin
    NeedSecurityWarn := False;
    WarnUrl := PendingWarnUrl;
    T := CurrentTab;
    if (T <> nil) and (not T.WarnedInsecure) then
    begin
      T.WarnedInsecure := True;
      if MessageDlg('Внимание! Опасное или незащищённое подключение (HTTP)',
        'Сайт ' + WarnUrl + ' не защищён шифрованием HTTPS или находится в списке опасных ресурсов!' + sLineBreak +
        'Ваши пароли и личные данные могут быть перехвачены.' + sLineBreak + sLineBreak +
        'Вернуться в безопасное место (Нажмите "Нет" чтобы остаться на свой страх и риск)?',
        mtWarning, [mbYes, mbNo], 0) = mrYes then
      begin
        T.Chromium.LoadURL('https://ya.ru');
      end;
    end;
  end;
end;

procedure TForm1.ForceCloseTimerTimer(Sender: TObject);
begin
  ForceCloseTimer.Enabled := False;
  CanCloseFlag := True;
  Close;
end;

procedure TForm1.ChromiumAfterCreated(Sender: TObject; const browser: ICefBrowser);
begin
  PostMessage(Handle, WM_APP + 1, 0, 0);
end;

procedure TForm1.ChromiumAddressChange(Sender: TObject; const browser: ICefBrowser; const frame: ICefFrame; const url: ustring);
var
  T: TBrowserTab;
  NewUrl: String;
begin
  if (frame = nil) or (not frame.IsMain) then Exit;
  T := FindTabByBrowser(browser);
  if T <> nil then
  begin
    NewUrl := UTF8Encode(url);
    if T.Url <> NewUrl then
      T.WarnedInsecure := False;
    T.Url := NewUrl;
    if T = CurrentTab then
    begin
      UrlEdit.Text := T.Url;
      UpdateSecurityLock(T.Url);
      RunQuickScan;
    end;
  end;
end;

procedure TForm1.ChromiumTitleChange(Sender: TObject; const browser: ICefBrowser; const title: ustring);
var
  T: TBrowserTab;
begin
  T := FindTabByBrowser(browser);
  if T <> nil then
  begin
    T.Title := UTF8Encode(title);
    if T = CurrentTab then
      Caption := T.Title + ' — CatPal 69';
    TabBarBox.Invalidate;
  end;
end;

procedure TForm1.ChromiumBeforeClose(Sender: TObject; const browser: ICefBrowser);
var
  i: Integer;
  T: TBrowserTab;
begin
  for i := Tabs.Count - 1 downto 0 do
  begin
    T := TBrowserTab(Tabs[i]);
    if (T.Chromium <> nil) and (T.Chromium.BrowserId = browser.Identifier) then
    begin
      Tabs.Delete(i);
      T.WinParent.Free;
      T.Chromium.Free;
      T.Free;
      Break;
    end;
  end;

  if Tabs.Count = 0 then
  begin
    CanCloseFlag := True;
    Close;
  end;
end;
procedure TForm1.ChromiumBeforeResourceLoad(Sender: TObject; const browser: ICefBrowser; const frame: ICefFrame;
  const request: ICefRequest; const callback: ICefCallback; out Result: TCefReturnValue);
var
  ReqUrl: String;
begin
  Result := RV_CONTINUE;
  if not ShieldEnabled then Exit;
  if request = nil then Exit;

  ReqUrl := LowerCase(UTF8Encode(request.Url));
  if (Pos('doubleclick.net', ReqUrl) > 0) or
     (Pos('googlesyndication.com', ReqUrl) > 0) or
     (Pos('adfox.ru', ReqUrl) > 0) or
     (Pos('an.yandex.ru', ReqUrl) > 0) then
  begin
    Inc(PendingBlockedCount);
    Result := RV_CANCEL;
  end;
end;

procedure TForm1.ChromiumCertificateError(Sender: TObject; const browser: ICefBrowser; certError: TCefErrorCode;
  const requestUrl: ustring; const sslInfo: ICefSslInfo; const callback: ICefCallback; out Result: Boolean);
begin
  PendingCertUrl := UTF8Encode(requestUrl);
  NeedCertWarn := True;
  if callback <> nil then
    callback.Cancel;
  Result := False;
end;

procedure TForm1.ChromiumBeforeDownload(Sender: TObject; const browser: ICefBrowser;
  const downloadItem: ICefDownloadItem; const suggestedName: ustring;
  const callback: ICefBeforeDownloadCallback);
var
  FileName, Ext: String;
begin
  if (downloadItem = nil) or (not downloadItem.IsValid) then Exit;
  FileName := UTF8Encode(suggestedName);
  Ext := LowerCase(ExtractFileExt(FileName));

  if ShieldEnabled and ((Ext = '.exe') or (Ext = '.bat') or (Ext = '.scr') or (Ext = '.vbs')) then
  begin
    Inc(PendingBlockedCount);
    PendingDownloadFile := FileName;
    NeedDownloadWarn := True;
    PendingStatusText := 'Загрузка заблокирована Веб-щитом: ' + FileName;
    Exit;
  end;

  if callback <> nil then
    callback.Cont(UTF8Decode(FileName), True);
end;

procedure TForm1.ChromiumDownloadUpdated(Sender: TObject; const browser: ICefBrowser;
  const downloadItem: ICefDownloadItem; const callback: ICefDownloadItemCallback);
var
  FileName: String;
begin
  if (downloadItem = nil) or (not downloadItem.IsValid) then Exit;
  FileName := ExtractFileName(UTF8Encode(downloadItem.FullPath));
  if FileName = '' then
    FileName := 'файл';

  if downloadItem.IsComplete then
    PendingStatusText := 'Загрузка завершена: ' + FileName
  else if downloadItem.IsCanceled then
    PendingStatusText := 'Загрузка отменена: ' + FileName
  else if downloadItem.IsInProgress then
  begin
    if downloadItem.PercentComplete >= 0 then
      PendingStatusText := Format('Скачивание %s: %d%%', [FileName, downloadItem.PercentComplete])
    else
      PendingStatusText := Format('Скачивание %s: %d КБ', [FileName, downloadItem.ReceivedBytes div 1024]);
  end;
end;

procedure TForm1.GoToAddress;
var
  Addr: String;
  T: TBrowserTab;
begin
  T := CurrentTab;
  if T = nil then Exit;
  Addr := Trim(UrlEdit.Text);
  if Addr = '' then Exit;

  if (Pos('://', Addr) = 0) and (Pos('.', Addr) > 0) and (Pos(' ', Addr) = 0) then
    Addr := 'https://' + Addr
  else if Pos('://', Addr) = 0 then
    Addr := 'https://google.com' + StringReplace(Addr, ' ', '+', [rfReplaceAll]);

  T.Chromium.LoadURL(UTF8Decode(Addr));
end;

procedure TForm1.UrlEditKeyPress(Sender: TObject; var Key: char);
begin
  if Key = #13 then
  begin
    Key := #0;
    GoToAddress;
  end;
end;

end.

