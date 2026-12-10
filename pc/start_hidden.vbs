' Starts the Teams mute bridge with no console window.
' To run it at login: press Win+R, type  shell:startup  , and put a shortcut to this file there.
Set fso = CreateObject("Scripting.FileSystemObject")
here = fso.GetParentFolderName(WScript.ScriptFullName)
CreateObject("WScript.Shell").Run "pythonw """ & here & "\teams_bridge.py""", 0, False
