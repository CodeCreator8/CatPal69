program CatPal69;

{$mode objfpc}{$H+}

uses
  {$IFDEF UNIX}
  cthreads,
  {$ENDIF}
  Interfaces,
  Forms,
  uCEFApplication,
  Unit1;

{$R *.res}

begin
  GlobalCEFApp := TCefApplication.Create;
    GlobalCEFApp.EnableGPU := False;

  if GlobalCEFApp.StartMainProcess then
  begin
    RequireDerivedFormResource := True;
  Application.Title:='CatPal 69';
  Application.Scaled:=True;
    Application.Initialize;
    Application.CreateForm(TForm1, Form1);
    Application.Run;
  end;
  DestroyGlobalCEFApp;
end.

