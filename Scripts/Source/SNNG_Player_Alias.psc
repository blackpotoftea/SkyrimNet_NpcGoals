Scriptname SNNG_Player_Alias extends ReferenceAlias  


event OnInit()
    startup()
endevent

event OnPlayerLoadGame()
    startup()
endevent


Function startup()
    (GetOwningQuest() as SNNG_Main).startup()
EndFunction