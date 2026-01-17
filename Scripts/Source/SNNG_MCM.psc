Scriptname SNNG_MCM extends Quest

SNNG_Main Property MainQuest Auto
GlobalVariable Property bDebugMode Auto

; MCM Helper events
Event OnConfigInit()
    UpdateDebugMode()
EndEvent

Event OnSettingChange(string a_ID)
    if a_ID == "bDebugMode:MCM"
        UpdateDebugMode()
    endif
EndEvent

Event OnPlayerLoadGame()
    UpdateDebugMode()
EndEvent

Function UpdateDebugMode()
    ; MCM Helper automatically syncs the GlobalVariable with the MCM setting
    bool debugEnabled = (bDebugMode.GetValue() as int) != 0
    MainQuest.setDeveloperMode(debugEnabled)

    if debugEnabled
        Debug.Notification("SkyrimNet NPC Goals: Debug Mode Enabled")
    endif
EndFunction

Function OnTriggerGoodBye()
    Debug.Notification("TriggerGoodBye button pressed!")
    MainQuest.debugdebugConsole("GoodBye event triggered from MCM")
EndFunction
