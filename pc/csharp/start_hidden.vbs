' Starts the C# Teams mute bridge with no console window.
' Build it first (see the README), then press Win+R, type shell:startup,
' and put a shortcut to this file there.
Set fso = CreateObject("Scripting.FileSystemObject")
here = fso.GetParentFolderName(WScript.ScriptFullName)
exe = here & "\bin\Release\net8.0-windows\win-x64\publish\TeamsMuteBridge.exe"
If Not fso.FileExists(exe) Then
  MsgBox "TeamsMuteBridge.exe was not found." & vbCrLf & vbCrLf & _
         "From pc\csharp run:" & vbCrLf & _
         "dotnet publish -c Release -r win-x64 --self-contained true -p:PublishSingleFile=true", _
         vbExclamation, "Teams Mute Bridge"
  WScript.Quit 1
End If
CreateObject("WScript.Shell").Run """" & exe & """", 0, False
