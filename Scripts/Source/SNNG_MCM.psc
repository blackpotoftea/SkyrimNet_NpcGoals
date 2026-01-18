Scriptname SNNG_MCM extends MCM_ConfigBase

SNNG_Main Property MainQuest Auto

; MCM Helper events
Event OnConfigInit()
    parent.OnConfigInit()
    LoadSettings()
EndEvent

Event OnGameReload()
    parent.OnGameReload()
    LoadSettings()
EndEvent

; Event OnSettingChange(string a_ID)
;     if a_ID == "bDebugMode:MCM"
;         OnScanNearbyNPCs()
;     endif
; EndEvent

Event OnPlayerLoadGame()
    LoadSettings()
EndEvent

Event OnPageSelect(String a_page)
    parent.OnPageSelect(a_page)

    ; Auto-scan nearby NPCs when page opens
    MainQuest.debugConsole("selecting mcm page: "+a_page)
    if a_page == "Settings"
        OnScanNearbyNPCs()
    endif
EndEvent

int Function GetVersion()
    return MainQuest.GetCurrentModVersion()
EndFunction



Function LoadSettings()
    MainQuest.setDeveloperMode(true)
EndFunction

Function OnTriggerGoodBye()
    Debug.Notification("TriggerGoodBye button pressed!")
    MainQuest.debugConsole("GoodBye event triggered from MCM")
EndFunction

; Store crosshair-targeted bed and NPC for assignment
ObjectReference Property targetedBed Auto Hidden
Actor Property targetedNPC Auto Hidden

; StorageUtil keys for dynamic lists
String Property NPC_NAMES_KEY = "SNNG_MCM_NearbyNPCNames" AutoReadOnly
String Property NPC_FORMIDS_KEY = "SNNG_MCM_NearbyNPCFormIDs" AutoReadOnly

; Scan for nearby NPCs and build dropdown list
Function OnScanNearbyNPCs()
    Actor player = Game.GetPlayer()
    float scanRadius = 5000.0 ; Scan within 5000 units

    ; Clear previous lists
    StorageUtil.StringListClear(self, NPC_NAMES_KEY)
    StorageUtil.FormListClear(self, NPC_FORMIDS_KEY)

    ; Add "None" as first option
    
    StorageUtil.FormListAdd(self, NPC_FORMIDS_KEY, None)

    ; Scan for nearby actors
    Cell playerCell = player.GetParentCell()
    int numRefs = playerCell.GetNumRefs(43) ; 43 = Actor type
    int i = 0
    int foundCount = 0

    while i < numRefs
        ObjectReference ref = playerCell.GetNthRef(i, 43)
        Actor npc = ref as Actor

        if npc && npc != player && !npc.IsDead() && player.GetDistance(npc) <= scanRadius
             MainQuest.debugConsole("adding: "+npc.GetDisplayName())
            StorageUtil.StringListAdd(self, NPC_NAMES_KEY, npc.GetDisplayName())
            StorageUtil.FormListAdd(self, NPC_FORMIDS_KEY, npc)
            foundCount += 1
        endif
        i += 1
    endWhile
    
    ; StorageUtil.StringListAdd(self, NPC_NAMES_KEY, "None")

    if foundCount == 0
        Debug.Notification("No NPCs found nearby within " + scanRadius + " units")
        MainQuest.debugConsole("Scan complete: No nearby NPCs found")
    else
        Debug.Notification("Found " + foundCount + " nearby NPCs")
        MainQuest.debugConsole("Scan complete: Found " + foundCount + " nearby NPCs")
    endif

    ; Update enum options dynamically
    String[] npcNameArray = StorageUtil.StringListToArray(self, NPC_NAMES_KEY)
    MainQuest.debugConsole("setting : "+npcNameArray.Length as string)
    if npcNameArray && npcNameArray.Length > 0
        SetMenuOptions("iSelectedNPC:BedPicker", npcNameArray, npcNameArray)
        ; SetModSettingInt("iSelectedNPC:BedPicker", 0)
        RefreshMenu()
    endif
EndFunction

; Get selected NPC by index from the FormList
Actor Function GetNPCByIndex(int index)
    ; if index <= 0
    ;     return None
    ; endif
    index = index + 1
    Form npcForm = StorageUtil.FormListGet(self, NPC_FORMIDS_KEY, index)
    MainQuest.debugConsole("selected actor: "+(npcForm as Actor).GetDisplayName())
    return npcForm as Actor
EndFunction

; Bed Picker - Capture crosshair-targeted bed
Function OnCaptureBed()
    ObjectReference crosshairRef = Game.GetCurrentCrosshairRef()

    if !crosshairRef
        MainQuest.debugConsole("Aim at a bed first")
        return
    endif

    ; Check if it's furniture (bed)
    if !crosshairRef.GetBaseObject() as Furniture
        MainQuest.debugConsole("Target is not furniture")
        return
    endif

    targetedBed = crosshairRef
    Debug.Notification("Bed captured: " + targetedBed.GetBaseObject().GetName())
    MainQuest.debugConsole("Captured bed: " + targetedBed.GetBaseObject().GetName())
EndFunction

; Bed Picker - Assign captured bed to selected NPC from dropdown
Function OnAssignBed()
    ; Get selected NPC index from ModSetting (enum stores int)
    MainQuest.debugConsole("selecting index: "+GetModSettingInt("iSelectedNPC:BedPicker"))
    int selectedIndex = GetModSettingInt("iSelectedNPC:BedPicker")

    ; Get the Actor by index from FormList
    Actor selectedNPC = GetNPCByIndex(selectedIndex)
    if !selectedNPC
        Debug.Notification("Selected NPC not found. Click 'Scan Nearby NPCs' to refresh the list")
        return
    endif

    if !targetedBed
        Debug.Notification("No bed captured - aim at a bed and click 'Capture Bed' first")
        return
    endif

    ; Assign the bed
    MainQuest.AssignSleepPlace(selectedNPC, targetedBed)

    Debug.Notification(selectedNPC.GetDisplayName() + " assigned to " + targetedBed.GetBaseObject().GetName())
    MainQuest.debugConsole("Assigned " + targetedBed.GetBaseObject().GetName() + " to " + selectedNPC.GetDisplayName())

    ; Clear captured bed
    targetedBed = None
EndFunction
