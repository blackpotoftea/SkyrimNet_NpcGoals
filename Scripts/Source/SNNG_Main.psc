Scriptname SNNG_Main extends Quest


Actor targetAct


bool debubMode = False

string mod_prefix = "SNNG"

function startup()
    debugConsole("SkyrimNet_NpcGoals Main loaded...")
    MiscUtil.PrintConsole("SkyrimNet_NpcGoals Main loaded...")
endfunction

int Function GetCurrentModVersion()
    return 1
EndFunction

Function AskQuest_Execute(Actor akActor1)
    if !akActor1
        debugConsole("[SkyrimNetInternal] FeedOnActor: Invalid actor(s)")
        return
    endif

    ; Build context with actor and player FormIDs (will be converted to UUIDs in template)
    String npcFormId = akActor1.GetFormID()
    String playerFormId = Game.GetPlayer().GetFormID()
    String contextJson = "{\"npcFormId\":" + npcFormId + ",\"playerFormId\":" + playerFormId + "}"

    debugConsole(akActor1.GetDisplayName() + " is thinking about your quests...")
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

    ; Auto-register NPC if not already tracked (required for bed claiming system)
    if !IsNPCRegistered(akActor1)
        RegisterNPC(akActor1)
    endif

    ; Build context with actor FormID and location
    String npcFormId = akActor1.GetFormID()
    String locationName = GetActorLocationName(akActor1)

    ; Get list of beds already claimed by other NPCs in this location
    String claimedBeds = GetClaimedBedFormIDs(locationName, akActor1)
    debugConsole("Claimed beds in " + locationName + ": '" + claimedBeds + "'")

    String contextJson = "{\"npcFormId\":" + npcFormId + ",\"location\":\"" + locationName + "\",\"claimedBedFormIDs\":\"" + claimedBeds + "\"}"

    debugConsole(akActor1.GetDisplayName() + " is searching for a place to sleep in " + locationName + "...")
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

    ; Check if actor already has a place to sleep
    if HasSleepPlace(akActor1)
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

    debugConsole(akActor1.GetDisplayName() + " is searching for storage...")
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

Bool Function IsTrackedNPC(Actor akActor)
    if !akActor
        return false
    endif
    return StorageUtil.FormListHas(None, mod_prefix+"_tracked_npcs", akActor)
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

    ; Check if actor already has a sleep place assigned in current location
    if HasSleepPlace(akActor)
        String locationName = GetActorLocationName(akActor)
        debugConsole(akActor.GetDisplayName() + " already has a place to sleep in " + locationName)
        return
    endif

    ; Set goal for finding a place to sleep
    String sleepPlaceGoal = "find a safe place to sleep and rest"
    StorageUtil.SetStringValue(akActor, mod_prefix+"_current_goal", sleepPlaceGoal)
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
    ObjectReference sleepPlaceRef = foundForm as ObjectReference

    if sleepPlaceRef
        AssignSleepPlace(targetAct, sleepPlaceRef)
        debugConsole(targetAct.GetDisplayName() + " found a place to sleep: " + sleepPlaceRef.GetBaseObject().GetName())
        SkyrimNetApi.RegisterDialogueToListener(targetAct, Game.GetPlayer(), "I found a good place to sleep. This " + sleepPlaceRef.GetBaseObject().GetName() + " will work perfectly.")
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

    ; Check if actor already has a storage container assigned in current location
    if HasStorage(akActor)
        String locationName = GetActorLocationName(akActor)
        debugConsole(akActor.GetDisplayName() + " already has storage in " + locationName)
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
        debugConsole(targetAct.GetDisplayName() + " found storage: " + storageRef.GetBaseObject().GetName())
        SkyrimNetApi.RegisterDialogueToListener(targetAct, Game.GetPlayer(), "I found a good place to store my things. This " + storageRef.GetBaseObject().GetName() + " will work.")
    else
        debugConsole("Error: Could not resolve FormID to ObjectReference: " + response)
        SkyrimNetApi.RegisterDialogueToListener(targetAct, Game.GetPlayer(), "Hmm, that container doesn't seem to exist anymore.")
    endif
EndFunction

; ===== LOCATION HELPERS =====

; Get actor's current location name for per-location storage
String Function GetActorLocationName(Actor akActor)
    if !akActor
        return "Unknown"
    endif

    Location loc = akActor.GetCurrentLocation()
    if loc
        String locName = loc.GetName()
        if locName != ""
            return locName
        endif
    endif

    ; Fallback for outdoor/wilderness areas
    return "Wilderness"
EndFunction

; ===== BED UTILITY FUNCTIONS =====

; Get a comma-separated list of FormIDs for beds already claimed in a location
String Function GetClaimedBedFormIDs(String locationName, Actor excludeActor)
    String claimedFormIDs = ""
    int npcCount = StorageUtil.FormListCount(None, mod_prefix+"_tracked_npcs")
    int i = 0
    bool first = true

    debugConsole("GetClaimedBedFormIDs: Checking " + npcCount + " tracked NPCs for location '" + locationName + "'")

    while i < npcCount
        Actor npc = StorageUtil.FormListGet(None, mod_prefix+"_tracked_npcs", i) as Actor
        if npc && npc != excludeActor
            String storageKey = mod_prefix+"_sleepPlace_"+locationName
            ObjectReference npcBed = StorageUtil.GetFormValue(npc, storageKey) as ObjectReference
            debugConsole("  NPC " + npc.GetDisplayName() + " - key: '" + storageKey + "' - hasBed: " + (npcBed != None))
            if npcBed
                if !first
                    claimedFormIDs += ","
                endif
                claimedFormIDs += npcBed.GetFormID()
                debugConsole("    Found claimed bed FormID: " + npcBed.GetFormID())
                first = false
            endif
        endif
        i += 1
    endWhile

    debugConsole("GetClaimedBedFormIDs result: '" + claimedFormIDs + "'")
    return claimedFormIDs
EndFunction

; Check if a bed is a double bed by examining its base object name
Bool Function IsDoubleBed(ObjectReference bedRef)
    if !bedRef
        return false
    endif

    ; Get the base object name - double beds have "Double" in the name
    ; Examples: NobleBedDouble01, UpperBedDouble01L vs BedrollHay01L
    Form baseForm = bedRef.GetBaseObject()
    if !baseForm
        return false
    endif
    string bedName = PO3_SKSEFunctions.GetFormEditorID(baseForm)

    debugConsole("bed base name: "+bedName)
    if StringUtil.Find(bedName, "Double") >= 0
        debugConsole("Bed '" + bedName + "' is a double bed")
        return true
    endif

    return false
EndFunction

; Check if a bed is currently occupied by another NPC in the current location
Bool Function IsBedOccupied(ObjectReference bedRef, Actor excludeActor, String currentLocation)
    if !bedRef
        return false
    endif

    ; Get all tracked NPCs
    int npcCount = StorageUtil.FormListCount(None, mod_prefix+"_tracked_npcs")
    int i = 0

    debugConsole("IsBedOccupied check: bedRef FormID=" + bedRef.GetFormID() + ", location=" + currentLocation + ", excludeActor=" + excludeActor.GetDisplayName())
    debugConsole("  Checking " + npcCount + " tracked NPCs...")

    while i < npcCount
        Actor npc = StorageUtil.FormListGet(None, mod_prefix+"_tracked_npcs", i) as Actor

        ; Skip the actor we're checking for (they're trying to claim this bed)
        if npc && npc != excludeActor
            ; Only check this NPC's bed in the CURRENT location
            String storageKey = mod_prefix+"_sleepPlace_"+currentLocation
            ObjectReference npcBed = StorageUtil.GetFormValue(npc, storageKey) as ObjectReference

            debugConsole("  Checking NPC " + npc.GetDisplayName() + " - key: " + storageKey + " - bed: " + (npcBed as String))

            ; If this NPC is using the same bed in this location
            if npcBed == bedRef
                debugConsole("  OCCUPIED! Bed already claimed by " + npc.GetDisplayName() + " in " + currentLocation)
                return true
            endif
        endif

        i += 1
    endWhile

    debugConsole("  Bed is available (not claimed by any tracked NPC)")
    return false
EndFunction

; Check if a bed can be claimed by an actor
Bool Function CanClaimBed(ObjectReference bedRef, Actor akActor, String currentLocation)
    if !bedRef || !akActor
        return false
    endif

    ; Check if bed is occupied in the current location
    if IsBedOccupied(bedRef, akActor, currentLocation)
        ; If it's a double bed, it can be shared
        if IsDoubleBed(bedRef)
            debugConsole("Bed is occupied but it's a double bed - can be shared")
            return true
        else
            debugConsole("Bed is occupied and it's a single bed - cannot claim")
            return false
        endif
    endif

    return true
EndFunction

; ===== SLEEP PLACE GETTERS/SETTERS =====

; Check if actor has sleep place assigned in current location
Bool Function HasSleepPlace(Actor akActor)
    if !akActor
        return false
    endif
    String locationName = GetActorLocationName(akActor)
    return StorageUtil.HasFormValue(akActor, mod_prefix+"_sleepPlace_"+locationName)
EndFunction

; Check if actor has storage assigned in current location
Bool Function HasStorage(Actor akActor)
    if !akActor
        return false
    endif
    String locationName = GetActorLocationName(akActor)
    return StorageUtil.HasFormValue(akActor, mod_prefix+"_storage_"+locationName)
EndFunction

; Assign sleep place to actor in their current location
Function AssignSleepPlace(Actor akActor, ObjectReference sleepPlaceRef)
    if !akActor || !sleepPlaceRef
        debugConsole("AssignSleepPlace: Invalid actor or sleep place reference")
        return
    endif

    ; Auto-register NPC if not already tracked (required for bed claiming system)
    if !IsNPCRegistered(akActor)
        RegisterNPC(akActor)
    endif

    String locationName = GetActorLocationName(akActor)

    ; Check if bed can be claimed (not occupied, or is a double bed)
    if !CanClaimBed(sleepPlaceRef, akActor, locationName)
        debugConsole("Cannot assign bed - already occupied by another NPC (single bed)")
        SkyrimNetApi.RegisterDialogueToListener(akActor, Game.GetPlayer(), "That bed is already being used by someone else. I'll need to find another one.")
        return
    endif

    ; Check if overwriting existing sleep place
    ObjectReference existingSleep = StorageUtil.GetFormValue(akActor, mod_prefix+"_sleepPlace_"+locationName) as ObjectReference
    if existingSleep
        debugConsole("WARNING: Overwriting existing sleep place for " + akActor.GetDisplayName() + " in " + locationName)
        debugConsole("  Old: " + existingSleep.GetBaseObject().GetName() + " → New: " + sleepPlaceRef.GetBaseObject().GetName())
    endif

    ; Check if it's a double bed
    Bool isDouble = IsDoubleBed(sleepPlaceRef)
    if isDouble
        debugConsole("Assigning DOUBLE bed - can be shared")
    ElseIf (true)
        debugConsole("Assigning single bed")
    endif

    StorageUtil.SetFormValue(akActor, mod_prefix+"_sleepPlace_"+locationName, sleepPlaceRef)

    ; Track this location for the NPC (for dynamic debug listing)
    if !StorageUtil.StringListHas(akActor, mod_prefix+"_locations", locationName)
        StorageUtil.StringListAdd(akActor, mod_prefix+"_locations", locationName)
    endif

    StorageUtil.UnsetStringValue(akActor, mod_prefix+"_current_goal")
    debugConsole("Assigned sleep place to " + akActor.GetDisplayName() + " in " + locationName + ": " + sleepPlaceRef.GetBaseObject().GetName())

    ; Auto-debug: List all locations for this NPC
    DebugListNPCLocations(akActor)
EndFunction

; Assign storage container to actor in their current location
Function AssignStorage(Actor akActor, ObjectReference storageRef)
    if !akActor || !storageRef
        debugConsole("AssignStorage: Invalid actor or storage reference")
        return
    endif

    String locationName = GetActorLocationName(akActor)

    ; Check if overwriting existing storage
    ObjectReference existingStorage = StorageUtil.GetFormValue(akActor, mod_prefix+"_storage_"+locationName) as ObjectReference
    if existingStorage
        debugConsole("WARNING: Overwriting existing storage for " + akActor.GetDisplayName() + " in " + locationName)
        debugConsole("  Old: " + existingStorage.GetBaseObject().GetName() + " → New: " + storageRef.GetBaseObject().GetName())
    endif

    StorageUtil.SetFormValue(akActor, mod_prefix+"_storage_"+locationName, storageRef)

    ; Track this location for the NPC (for dynamic debug listing)
    if !StorageUtil.StringListHas(akActor, mod_prefix+"_locations", locationName)
        StorageUtil.StringListAdd(akActor, mod_prefix+"_locations", locationName)
    endif

    StorageUtil.UnsetStringValue(akActor, mod_prefix+"_current_goal")
    debugConsole("Assigned storage to " + akActor.GetDisplayName() + " in " + locationName + ": " + storageRef.GetBaseObject().GetName())

    ; Auto-debug: List all locations for this NPC
    DebugListNPCLocations(akActor)
EndFunction

; Get actor's assigned sleep place for their current location
ObjectReference Function GetSleepPlace(Actor akActor)
    if !akActor
        return None
    endif
    String locationName = GetActorLocationName(akActor)
    return StorageUtil.GetFormValue(akActor, mod_prefix+"_sleepPlace_"+locationName) as ObjectReference
EndFunction

; Get actor's assigned storage for their current location
ObjectReference Function GetStorage(Actor akActor)
    if !akActor
        return None
    endif
    String locationName = GetActorLocationName(akActor)
    return StorageUtil.GetFormValue(akActor, mod_prefix+"_storage_"+locationName) as ObjectReference
EndFunction

; Get actor's current goal
String Function GetCurrentGoal(Actor akActor)
    if !akActor
        return ""
    endif
    return StorageUtil.GetStringValue(akActor, mod_prefix+"_current_goal", "")
EndFunction

; ===== DEBUG FUNCTIONS =====

; Debug: List all sleep places and storage for an NPC across all locations
Function DebugListNPCLocations(Actor akActor)
    if !akActor
        debugConsole("DebugListNPCLocations: Invalid actor")
        return
    endif

    debugConsole("===== " + akActor.GetDisplayName() + " - All Locations =====")

    ; Current location
    String currentLoc = GetActorLocationName(akActor)
    debugConsole("Current Location: " + currentLoc)

    ; Get dynamically tracked locations for this NPC
    int locationCount = StorageUtil.StringListCount(akActor, mod_prefix+"_locations")

    if locationCount == 0
        debugConsole("  No locations tracked yet for this NPC")
    else
        debugConsole("  Total tracked locations: " + locationCount)

        ; Iterate through all tracked locations
        int i = 0
        while i < locationCount
            String loc = StorageUtil.StringListGet(akActor, mod_prefix+"_locations", i)

            ; Mark current location
            String marker = ""
            if loc == currentLoc
                marker = " ← CURRENT"
            endif

            ObjectReference sleepRef = StorageUtil.GetFormValue(akActor, mod_prefix+"_sleepPlace_"+loc) as ObjectReference
            ObjectReference storageRef = StorageUtil.GetFormValue(akActor, mod_prefix+"_storage_"+loc) as ObjectReference

            debugConsole("  [" + loc + "]" + marker)

            if sleepRef
                debugConsole("    Sleep: " + sleepRef.GetBaseObject().GetName() + " (FormID: " + sleepRef.GetFormID() + ")")
            else
                debugConsole("    Sleep: NONE")
            endif

            if storageRef
                debugConsole("    Storage: " + storageRef.GetBaseObject().GetName() + " (FormID: " + storageRef.GetFormID() + ")")
            else
                debugConsole("    Storage: NONE")
            endif

            i += 1
        endWhile
    endif

    debugConsole("===== End of Location List =====")
EndFunction

; Clear all goals and assignments for an actor
Function ClearActorData(Actor akActor)
    if !akActor
        debugConsole("ClearActorData: Invalid actor")
        return
    endif

    ; Note: Per-location data (sleepPlace_*, storage_*) is intentionally kept
    ; Clear only generic/old data
    StorageUtil.UnsetFormValue(akActor, mod_prefix+"_sleepPlace")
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
        if npc && !HasSleepPlace(npc)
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

function console(string in)
    MiscUtil.PrintConsole("SNNG: "+in)
    Debug.Trace("SNNG: "+in)
EndFunction

bool Function isEnabledDeveloperMode()
    return debubMode
EndFunction

Function setDeveloperMode(bool status)
    debubMode = status
EndFunction