; Instalador do Utas (Inno Setup 6). Compile com:
;   ISCC.exe /DAppVersion=1.0.0 windows\installer\utas.iss
; Antes, gere o app: flutter build windows --release

#ifndef AppVersion
  #define AppVersion "0.0.0-dev"
#endif

[Setup]
; AppId identifica o Utas entre versões: NUNCA altere.
AppId={{D86D05CC-F1E2-4D2A-B7FF-73445C53C245}
AppName=Utas
AppVersion={#AppVersion}
; Sem a versão no nome (assistente e Aplicativos instalados); ela fica só na coluna Versão.
AppVerName=Utas
UninstallDisplayName=Utas
AppPublisher=João Casali
DefaultDirName={localappdata}\Programs\Utas
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
CloseApplications=yes
ChangesEnvironment=yes
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
SetupIconFile=..\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\utas.exe
OutputDir=..\..\build\installer
OutputBaseFilename=Utas-Setup-{#AppVersion}
ShowLanguageDialog=auto
Compression=lzma2
SolidCompression=yes
WizardStyle=modern

[Languages]
Name: "brazilianportuguese"; MessagesFile: "compiler:Languages\BrazilianPortuguese.isl"
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
; O curinga leva também o utas-scan.exe (comando de terminal), gerado antes por dart compile exe.
; A pasta "paineis" (JSONs do usuário) não é do instalador: nasce no primeiro uso e sobrevive a reinstalar e desinstalar.
Source: "..\..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: recursesubdirs createallsubdirs ignoreversion

[Icons]
Name: "{userprograms}\Utas"; Filename: "{app}\utas.exe"
Name: "{userdesktop}\Utas"; Filename: "{app}\utas.exe"; Tasks: desktopicon

[Registry]
; Endereço utas: (igual ao scripts\registrar-protocolo.ps1)
Root: HKCU; Subkey: "Software\Classes\utas"; ValueType: string; ValueName: ""; ValueData: "URL:Utas"; Flags: uninsdeletekey
Root: HKCU; Subkey: "Software\Classes\utas"; ValueType: string; ValueName: "URL Protocol"; ValueData: ""
Root: HKCU; Subkey: "Software\Classes\utas\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\utas.exe"" ""%1"""

[Code]
const
  EnvKey = 'Environment';

// Tira a barra final e põe em minúsculas, para comparar entradas do PATH.
function Normaliza(const S: string): string;
begin
  Result := Lowercase(Trim(S));
  while (Length(Result) > 0) and (Result[Length(Result)] = '\') do
    Delete(Result, Length(Result), 1);
end;

// Diz se o PATH já tem a pasta (sem diferenciar maiúsculas nem a barra final).
function TemNoPath(const Path, Dir: string): Boolean;
var
  Resto, Item: string;
  P: Integer;
begin
  Result := False;
  Resto := Path;
  while Resto <> '' do
  begin
    P := Pos(';', Resto);
    if P = 0 then
    begin
      Item := Resto;
      Resto := '';
    end
    else
    begin
      Item := Copy(Resto, 1, P - 1);
      Resto := Copy(Resto, P + 1, MaxInt);
    end;
    if (Item <> '') and (Normaliza(Item) = Normaliza(Dir)) then
    begin
      Result := True;
      Exit;
    end;
  end;
end;

// Devolve o PATH sem a pasta informada.
function SemNoPath(const Path, Dir: string): string;
var
  Resto, Item: string;
  P: Integer;
begin
  Result := '';
  Resto := Path;
  while Resto <> '' do
  begin
    P := Pos(';', Resto);
    if P = 0 then
    begin
      Item := Resto;
      Resto := '';
    end
    else
    begin
      Item := Copy(Resto, 1, P - 1);
      Resto := Copy(Resto, P + 1, MaxInt);
    end;
    if (Item <> '') and (Normaliza(Item) <> Normaliza(Dir)) then
    begin
      if Result <> '' then
        Result := Result + ';';
      Result := Result + Item;
    end;
  end;
end;

procedure CurStepChanged(CurStep: TSetupStep);
var
  Path: string;
begin
  if CurStep = ssPostInstall then
  begin
    if not RegQueryStringValue(HKCU, EnvKey, 'Path', Path) then
      Path := '';
    if not TemNoPath(Path, ExpandConstant('{app}')) then
    begin
      if (Path <> '') and (Path[Length(Path)] <> ';') then
        Path := Path + ';';
      Path := Path + ExpandConstant('{app}');
      RegWriteExpandStringValue(HKCU, EnvKey, 'Path', Path);
    end;
  end;
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
var
  Path: string;
begin
  if CurUninstallStep = usPostUninstall then
  begin
    if RegQueryStringValue(HKCU, EnvKey, 'Path', Path) then
      if TemNoPath(Path, ExpandConstant('{app}')) then
        RegWriteExpandStringValue(HKCU, EnvKey, 'Path', SemNoPath(Path, ExpandConstant('{app}')));
  end;
end;