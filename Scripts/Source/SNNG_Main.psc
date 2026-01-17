Scriptname SNNG_Main extends Quest


Actor targetAct


bool debubMode = False

string mod_prefix = "SNNG"

function startup()
    debugConsole("SkyrimNet_NpcGoals Main loaded...")
    MiscUtil.PrintConsole("SkyrimNet_NpcGoals Main loaded...")
endfunction


Function AskQuest_Execute(Actor akActor1)
    if !akActor1
        debugConsole("[SkyrimNetInternal] FeedOnActor: Invalid actor(s)")
        return
    endif

    ; Build context with actor and player FormIDs (will be converted to UUIDs in template)
    String npcFormId = akActor1.GetFormID()
    String playerFormId = Game.GetPlayer().GetFormID()
    String contextJson = "{\"npcFormId\":" + npcFormId + ",\"playerFormId\":" + playerFormId + "}"

    debugdebugConsole(akActor1.GetDisplayName() + " is thinking about your quests...")
    targetAct = akActor1
    ; Send to LLM
    int result = SkyrimNetApi.SendCustomPromptToLLM( \
        "pick_quest", \
        "", \
        contextJson, \
        Self as Quest, \
        "SNNG_Main", \
        "OnQuestAdviceGiven" \
    )

    ; Check result
    if result == 1
        debugConsole("[SNNG] Quest advice prompt sent successfully")
    elseif result == -1
        debugConsole("Error: Prompt name is empty")
    elseif result == -2
        debugConsole("Error: Invalid callback parameters")
    elseif result == -3
        debugConsole("Error: LLM configuration failed")
    endif
EndFunction

; Callback when LLM gives quest advice
Function OnQuestAdviceGiven(String response, int success)
    If success != 1
        debugConsole("Failed customLLM request: " + success)
        return
    EndIf

    debugConsole("Quest advice received")
    debugConsole("[SNNG] Quest advice: " + response)
    SkyrimNetApi.RegisterDialogueToListener(targetAct, Game.GetPlayer(), response)
EndFunction


bool Function AskQuest_IsEligible(Actor akActor1)
    if !akActor1
        debugConsole("Invalid targets: Invalid actor(s)")
        return false
    endif
    return true
EndFunction

; ===== FIND PLACE TO SLEEP ACTION =====

Function FindPlaceToSleep_Execute(Actor akActor1)
    if !akActor1
        debugConsole("[SNNG] FindPlaceToSleep_Execute: Invalid actor")
        return
    endif

    ; Build context with actor FormID
    String npcFormId = akActor1.GetFormID()
    String contextJson = "{\"npcFormId\":" + npcFormId + "}"

    debugdebugConsole(akActor1.GetDisplayName() + " is searching for a place to sleep...")
    targetAct = akActor1

    ; Send to LLM with find_place_to_sleep prompt
    int result = SkyrimNetApi.SendCustomPromptToLLM( \
        "find_place_to_sleep", \
        "", \
        contextJson, \
        Self as Quest, \
        "SNNG_Main", \
        "OnPlaceToSleepFound" \
    )

    ; Check result
    if result == 1
        debugConsole("[SNNG] Find place to sleep prompt sent successfully")
    elseif result == -1
        debugConsole("Error: Prompt name is empty")
    elseif result == -2
        debugConsole("Error: Invalid callback parameters")
    elseif result == -3
        debugConsole("Error: LLM configuration failed")
    endif
EndFunction

bool Function FindPlaceToSleep_IsEligible(Actor akActor1)
    if !akActor1
        debugConsole("FindPlaceToSleep_IsEligible: Invalid actor")
        return false
    endif

    ; Check if actor already has shelter
    if HasShelter(akActor1)
        debugConsole("FindPlaceToSleep_IsEligible: " + akActor1.GetDisplayName() + " already has a place to sleep")
        return false
    endif

    return true
EndFunction

; ===== FIND STORAGE ACTION =====

Function FindStorage_Execute(Actor akActor1)
    if !akActor1
        debugConsole("[SNNG] FindStorage_Execute: Invalid actor")
        return
    endif

    ; Build context with actor FormID
    String npcFormId = akActor1.GetFormID()
    String contextJson = "{\"npcFormId\":" + npcFormId + "}"

    debugdebugConsole(akActor1.GetDisplayName() + " is searching for storage...")
    targetAct = akActor1

    ; Send to LLM with find_storage prompt
    int result = SkyrimNetApi.SendCustomPromptToLLM( \
        "find_storage", \
        "", \
        contextJson, \
        Self as Quest, \
        "SNNG_Main", \
        "OnStorageFound" \
    )

    ; Check result
    if result == 1
        debugConsole("[SNNG] Find storage prompt sent successfully")
    elseif result == -1
        debugConsole("Error: Prompt name is empty")
    elseif result == -2
        debugConsole("Error: Invalid callback parameters")
    elseif result == -3
        debugConsole("Error: LLM configuration failed")
    endif
EndFunction

bool Function FindStorage_IsEligible(Actor akActor1)
    if !akActor1
        debugConsole("FindStorage_IsEligible: Invalid actor")
        return false
    endif

    ; Check if actor already has storage
    if HasStorage(akActor1)
        debugConsole("FindStorage_IsEligible: " + akActor1.GetDisplayName() + " already has storage")
        return false
    endif

    return true
EndFunction

Function setCurrentGoals()
    Actor serana = getActorSerana()
    StorageUtil.SetStringValue(serana, mod_prefix+"_goals", "buy voidsalts, nightshade and couple of empty potions.")
Endfunction

; ===== GOAL GENERATION FUNCTIONS =====

; Register an NPC to be tracked by the system
Function RegisterNPC(Actor akActor)
    if !akActor
        debugConsole("RegisterNPC: Invalid actor")
        return
    endif

    ; Add NPC to the tracked list if not already present
    if !StorageUtil.FormListHas(None, mod_prefix+"_tracked_npcs", akActor)
        StorageUtil.FormListAdd(None, mod_prefix+"_tracked_npcs", akActor)
        debugConsole("Registered NPC: " + akActor.GetDisplayName())
    else
        debugConsole("NPC already registered: " + akActor.GetDisplayName())
    endif
EndFunction

; Unregister an NPC from the tracking system
Function UnregisterNPC(Actor akActor)
    if !akActor
        debugConsole("UnregisterNPC: Invalid actor")
        return
    endif

    StorageUtil.FormListRemove(None, mod_prefix+"_tracked_npcs", akActor)
    ClearActorData(akActor)
    debugConsole("Unregistered NPC: " + akActor.GetDisplayName())
EndFunction

; Check if an NPC is registered
Bool Function IsNPCRegistered(Actor akActor)
    if !akActor
        return false
    endif
    return StorageUtil.FormListHas(None, mod_prefix+"_tracked_npcs", akActor)
EndFunction

; Get all tracked NPCs
Actor[] Function GetAllTrackedNPCs()
    int count = StorageUtil.FormListCount(None, mod_prefix+"_tracked_npcs")
    Actor[] npcs = new Actor[128]

    if count > 128
        debugConsole("Warning: More than 128 tracked NPCs, truncating list")
        count = 128
    endif

    int i = 0
    while i < count
        npcs[i] = StorageUtil.FormListGet(None, mod_prefix+"_tracked_npcs", i) as Actor
        i += 1
    endWhile

    return npcs
EndFunction

; Get count of tracked NPCs
Int Function GetTrackedNPCCount()
    return StorageUtil.FormListCount(None, mod_prefix+"_tracked_npcs")
EndFunction

; Generate goal to find a place to sleep
Function GenerateGoal_FindPlaceToSleep(Actor akActor)
    if !akActor
        debugConsole("GenerateGoal_FindPlaceToSleep: Invalid actor")
        return
    endif

    ; Check if actor already has a shelter assigned
    if StorageUtil.HasFormValue(akActor, mod_prefix+"_shelter")
        debugConsole(akActor.GetDisplayName() + " already has a place to sleep assigned")
        return
    endif

    ; Set goal for finding a place to sleep
    String shelterGoal = "find a safe place to sleep and rest"
    StorageUtil.SetStringValue(akActor, mod_prefix+"_current_goal", shelterGoal)
    debugConsole("Generated place to sleep goal for " + akActor.GetDisplayName())
EndFunction

; Execute LLM prompt to find a place to sleep automatically
Function ExecuteFindPlaceToSleep(Actor akActor)
    if !akActor
        debugConsole("ExecuteFindPlaceToSleep: Invalid actor")
        return
    endif

    ; Build context with actor FormID
    String npcFormId = akActor.GetFormID()
    String contextJson = "{\"npcFormId\":" + npcFormId + "}"

    debugConsole("Searching for a place to sleep for " + akActor.GetDisplayName() + "...")
    targetAct = akActor

    ; Send to LLM with find_place_to_sleep prompt
    int result = SkyrimNetApi.SendCustomPromptToLLM( \
        "find_place_to_sleep", \
        "", \
        contextJson, \
        Self as Quest, \
        "SNNG_Main", \
        "OnPlaceToSleepFound" \
    )

    ; Check result
    if result == 1
        debugConsole("[SNNG] Find place to sleep prompt sent successfully")
    elseif result == -1
        debugConsole("Error: Prompt name is empty")
    elseif result == -2
        debugConsole("Error: Invalid callback parameters")
    elseif result == -3
        debugConsole("Error: LLM configuration failed")
    endif
EndFunction

; Callback when LLM finds a place to sleep
Function OnPlaceToSleepFound(String response, int success)
    If success != 1
        debugConsole("Failed find_place_to_sleep request: " + success)
        return
    EndIf

    debugConsole("Place to sleep search result: " + response)

    ; Check if no place to sleep was found
    if response == "NONE"
        debugConsole("No suitable place to sleep found for " + targetAct.GetDisplayName())
        SkyrimNetApi.RegisterDialogueToListener(targetAct, Game.GetPlayer(), "I couldn't find a suitable place to sleep around here.")
        return
    endif

    ; Convert FormID string to int, then get ObjectReference
    debugConsole("Found place to sleep with FormID: " + response + " for " + targetAct.GetDisplayName())

    int formId = response as int
    if formId == 0 && response != "0"
        debugConsole("Error: Failed to parse FormID: " + response)
        SkyrimNetApi.RegisterDialogueToListener(targetAct, Game.GetPlayer(), "Hmm, I couldn't identify that location.")
        return
    endif

    Form foundForm = Game.GetFormEx(formId)
    ObjectReference shelterRef = foundForm as ObjectReference

    if shelterRef
        AssignShelter(targetAct, shelterRef)
        debugdebugConsole(targetAct.GetDisplayName() + " found a place to sleep: " + shelterRef.GetBaseObject().GetName())
        SkyrimNetApi.RegisterDialogueToListener(targetAct, Game.GetPlayer(), "I found a good place to sleep. This " + shelterRef.GetBaseObject().GetName() + " will work perfectly.")
    else
        debugConsole("Error: Could not resolve FormID to ObjectReference: " + response)
        SkyrimNetApi.RegisterDialogueToListener(targetAct, Game.GetPlayer(), "Hmm, that place doesn't seem to exist anymore.")
    endif
EndFunction

; Generate goal to find storage container
Function GenerateGoal_FindStorage(Actor akActor)
    if !akActor
        debugConsole("GenerateGoal_FindStorage: Invalid actor")
        return
    endif

    ; Check if actor already has a storage container assigned
    if StorageUtil.HasFormValue(akActor, mod_prefix+"_storage")
        debugConsole(akActor.GetDisplayName() + " already has storage assigned")
        return
    endif

    ; Set goal for finding storage
    String storageGoal = "find a safe container to store personal belongings"
    StorageUtil.SetStringValue(akActor, mod_prefix+"_current_goal", storageGoal)
    debugConsole("Generated storage goal for " + akActor.GetDisplayName())
EndFunction

; Execute LLM prompt to find storage automatically
Function ExecuteFindStorage(Actor akActor)
    if !akActor
        debugConsole("ExecuteFindStorage: Invalid actor")
        return
    endif

    ; Build context with actor FormID
    String npcFormId = akActor.GetFormID()
    String contextJson = "{\"npcFormId\":" + npcFormId + "}"

    debugConsole("Searching for storage for " + akActor.GetDisplayName() + "...")
    targetAct = akActor

    ; Send to LLM with find_storage prompt
    int result = SkyrimNetApi.SendCustomPromptToLLM( \
        "find_storage", \
        "", \
        contextJson, \
        Self as Quest, \
        "SNNG_Main", \
        "OnStorageFound" \
    )

    ; Check result
    if result == 1
        debugConsole("[SNNG] Find storage prompt sent successfully")
    elseif result == -1
        debugConsole("Error: Prompt name is empty")
    elseif result == -2
        debugConsole("Error: Invalid callback parameters")
    elseif result == -3
        debugConsole("Error: LLM configuration failed")
    endif
EndFunction

; Callback when LLM finds storage
Function OnStorageFound(String response, int success)
    If success != 1
        debugConsole("Failed find_storage request: " + success)
        return
    EndIf

    debugConsole("Storage search result: " + response)

    ; Check if no storage was found
    if response == "NONE"
        debugConsole("No suitable storage found for " + targetAct.GetDisplayName())
        return
    endif

    ; Convert FormID string to int, then get ObjectReference
    debugConsole("Found storage with FormID: " + response + " for " + targetAct.GetDisplayName())

    int formId = response as int
    if formId == 0 && response != "0"
        debugConsole("Error: Failed to parse FormID: " + response)
        SkyrimNetApi.RegisterDialogueToListener(targetAct, Game.GetPlayer(), "Hmm, I couldn't identify that container.")
        return
    endif

    Form foundForm = Game.GetFormEx(formId)
    ObjectReference storageRef = foundForm as ObjectReference

    if storageRef
        AssignStorage(targetAct, storageRef)
        debugdebugConsole(targetAct.GetDisplayName() + " found storage: " + storageRef.GetBaseObject().GetName())
        SkyrimNetApi.RegisterDialogueToListener(targetAct, Game.GetPlayer(), "I found a good place to store my things. This " + storageRef.GetBaseObject().GetName() + " will work.")
    else
        debugConsole("Error: Could not resolve FormID to ObjectReference: " + response)
        SkyrimNetApi.RegisterDialogueToListener(targetAct, Game.GetPlayer(), "Hmm, that container doesn't seem to exist anymore.")
    endif
EndFunction

; Check if actor has shelter assigned
Bool Function HasShelter(Actor akActor)
    if !akActor
        return false
    endif
    return StorageUtil.HasFormValue(akActor, mod_prefix+"_shelter")
EndFunction

; Check if actor has storage assigned
Bool Function HasStorage(Actor akActor)
    if !akActor
        return false
    endif
    return StorageUtil.HasFormValue(akActor, mod_prefix+"_storage")
EndFunction

; Assign shelter to actor
Function AssignShelter(Actor akActor, ObjectReference shelterRef)
    if !akActor || !shelterRef
        debugConsole("AssignShelter: Invalid actor or shelter reference")
        return
    endif

    StorageUtil.SetFormValue(akActor, mod_prefix+"_shelter", shelterRef)
    StorageUtil.UnsetStringValue(akActor, mod_prefix+"_current_goal")
    debugConsole("Assigned shelter to " + akActor.GetDisplayName())
EndFunction

; Assign storage container to actor
Function AssignStorage(Actor akActor, ObjectReference storageRef)
    if !akActor || !storageRef
        debugConsole("AssignStorage: Invalid actor or storage reference")
        return
    endif

    StorageUtil.SetFormValue(akActor, mod_prefix+"_storage", storageRef)
    StorageUtil.UnsetStringValue(akActor, mod_prefix+"_current_goal")
    debugConsole("Assigned storage to " + akActor.GetDisplayName())
EndFunction

; Get actor's assigned shelter
ObjectReference Function GetShelter(Actor akActor)
    if !akActor
        return None
    endif
    return StorageUtil.GetFormValue(akActor, mod_prefix+"_shelter") as ObjectReference
EndFunction

; Get actor's assigned storage
ObjectReference Function GetStorage(Actor akActor)
    if !akActor
        return None
    endif
    return StorageUtil.GetFormValue(akActor, mod_prefix+"_storage") as ObjectReference
EndFunction

; Get actor's current goal
String Function GetCurrentGoal(Actor akActor)
    if !akActor
        return ""
    endif
    return StorageUtil.GetStringValue(akActor, mod_prefix+"_current_goal", "")
EndFunction

; Clear all goals and assignments for an actor
Function ClearActorData(Actor akActor)
    if !akActor
        debugConsole("ClearActorData: Invalid actor")
        return
    endif

    StorageUtil.UnsetFormValue(akActor, mod_prefix+"_shelter")
    StorageUtil.UnsetFormValue(akActor, mod_prefix+"_storage")
    StorageUtil.UnsetStringValue(akActor, mod_prefix+"_current_goal")
    StorageUtil.UnsetStringValue(akActor, mod_prefix+"_goals")
    debugConsole("Cleared all data for " + akActor.GetDisplayName())
EndFunction

; ===== BATCH OPERATIONS =====

; Generate goals for all NPCs that need a place to sleep
Function GenerateAllPlaceToSleepGoals()
    int count = GetTrackedNPCCount()
    int i = 0
    int generated = 0

    while i < count
        Actor npc = StorageUtil.FormListGet(None, mod_prefix+"_tracked_npcs", i) as Actor
        if npc && !HasShelter(npc)
            GenerateGoal_FindPlaceToSleep(npc)
            generated += 1
        endif
        i += 1
    endWhile

    debugConsole("Generated place to sleep goals for " + generated + " NPCs")
EndFunction

; Generate goals for all NPCs that need storage
Function GenerateAllStorageGoals()
    int count = GetTrackedNPCCount()
    int i = 0
    int generated = 0

    while i < count
        Actor npc = StorageUtil.FormListGet(None, mod_prefix+"_tracked_npcs", i) as Actor
        if npc && !HasStorage(npc)
            GenerateGoal_FindStorage(npc)
            generated += 1
        endif
        i += 1
    endWhile

    debugConsole("Generated storage goals for " + generated + " NPCs")
EndFunction

; Get NPC by index from tracked list
Actor Function GetTrackedNPCByIndex(int index)
    if index < 0 || index >= GetTrackedNPCCount()
        debugConsole("GetTrackedNPCByIndex: Invalid index " + index)
        return None
    endif

    return StorageUtil.FormListGet(None, mod_prefix+"_tracked_npcs", index) as Actor
EndFunction


Actor Function getActorSerana()
    Actor Serana = Game.GetFormFromFile(0x00002B74, "Dawnguard.esm") as Actor
    return Serana
Endfunction

function debugConsole(string in)
    if isEnabledDeveloperMode()
        MiscUtil.PrintConsole("SNNG: DEBUG: "+in)
        Debug.Trace("SNNG: DEBUG: "+in)
    endif
EndFunction

function debugdebugConsole(string in)
    MiscUtil.PrintConsole("SNNG: "+in)
    Debug.Trace("SNNG: "+in)
EndFunction


bool Function isEnabledDeveloperMode()
    return debubMode
EndFunction

Function setDeveloperMode(bool status)
    debubMode = status
EndFunction