#Requires AutoHotkey v2.0
#SingleInstance Off
#NoTrayIcon
SendMode "Input"
SetTitleMatchMode 2
global DryRun := A_Args.Length = 1 && (A_Args[1] = "--self-test" || A_Args[1] = "--integration-test")
global IntegrationTest := A_Args.Length = 1 && A_Args[1] = "--integration-test"
global TargetHwnd := 0
global Steps := []
global WorkspaceMask := 31
global WorkspaceTestCalls := []
global HelperActions := Map(
    "initials", Initials, "charge-slip", ChargeSlip, "timestamp", Timestamp,
    "mse", Mse, "mse-fast", MseFast, "follow-up-mse", FollowUpMse,
    "sid", Sid, "plan-navigation", PlanNavigation, "mse-navigation", MseNavigation,
    "hpi", Hpi, "launch-advancedmd", LaunchAdvancedMD, "morning-startup", MorningStartup,
    "blueprint-chart", BlueprintChartTelehealth, "it-ticket", ItTicket, "schedule-email", ScheduleEmail,
    "copilot", Copilot, "espanso", Espanso, "copy-back", CopyBack, "join-zoom", JoinZoom,
    "end-zoom", EndZoom, "teams-call-clipboard", TeamsCallClipboard,
    "workspace-start", StartDayWorkspace, "open-teams", OpenTeams, "close-apps", CloseApplications,
    "place-ready-amd", PlaceReadyAdvancedMD)
if DryRun {
    TestZoomPlacement()
    TestAMDStartup()
    TestWorkspaceBounds(IntegrationTest)
    TestCloseApplicationPolicy()
    if IntegrationTest
        TestCloseApplicationsUI()
    TestGeneralChromeSelection()
    TestWorkspaceAutomation()
    TestClipboardPhoneNumber()
    if !BlueprintChartAddressAllowed("clinician.blueprint.ai/sessions")
        || !BlueprintChartAddressAllowed("https://clinician.blueprint.ai/patient/example")
        || BlueprintChartAddressAllowed("https://clinician.blueprint.ai/login?next=/sessions")
        || BlueprintChartAddressAllowed("https://clinician.blueprint.ai.example/sessions")
        || BlueprintChartAddressAllowed("http://clinician.blueprint.ai/sessions")
        ExitApp 1
    if !IsAdvancedMDEhrTitle("AdvancedMD-EHR - Google Chrome")
        || !IsAdvancedMDEhrTitle("AdvancedMD - EHR")
        || !IsAdvancedMDEhrTitle("advancedmd – ehr")
        || IsAdvancedMDEhrTitle("Login | AdvancedMD")
        || IsAdvancedMDEhrTitle("General Chrome")
        ExitApp 1
    if RequiresOriginWindow("launch-advancedmd") || !RequiresOriginWindow("mse")
        ExitApp 1
    left := LeftmostDisplay([{Left: 1920, Top: 0, Right: 3840, Bottom: 1080},
        {Left: 0, Top: 0, Right: 1920, Bottom: 1080}])
    if left.Left != 0
        ExitApp 1
    left := LeftmostDisplay([{Left: 0, Top: 0, Right: 1920, Bottom: 1080},
        {Left: -1920, Top: 0, Right: 0, Bottom: 1080}])
    if left.Left != -1920
        ExitApp 1
    for action, fn in HelperActions {
        Steps := []
        fn.Call()
        if Steps.Length = 0
            ExitApp 1
        if action = "blueprint-chart" && (Steps.Length != 16
            || Steps[1][1] != "Send" || Steps[1][2] != "{Tab 4}"
            || Steps[2][1] != "VerifyFocus" || Steps[2][2] != "New appointment"
            || Steps[3][1] != "Send" || Steps[3][2] != "{Down}"
            || Steps[4][1] != "VerifyFocus" || Steps[4][2] != "Record live appointment"
            || Steps[5][1] != "Send" || Steps[5][2] != "{Enter}"
            || Steps[6][1] != "Select" || Steps[6][2] != "Telehealth"
            || Steps[7][1] != "Verify" || Steps[7][2] != "Share telehealth audio + begin recording"
            || Steps[8][1] != "Send" || Steps[8][2] != "{Tab 3}"
            || Steps[9][1] != "VerifyFocus" || Steps[9][2] != "Share telehealth audio + begin recording"
            || Steps[10][1] != "Send" || Steps[10][2] != "{Enter}"
            || Steps[11][1] != "Picker key" || Steps[11][2] != "{Tab 2}"
            || Steps[12][1] != "Picker key" || Steps[12][2] != "{Tab}"
            || Steps[13][1] != "Check focus" || Steps[13][2] != "System audio"
            || Steps[14][1] != "Picker key" || Steps[14][2] != "{Space}"
            || Steps[15][1] != "Picker key" || Steps[15][2] != "{Tab}"
            || Steps[16][1] != "Checked Enter" || Steps[16][2] != "Share")
            ExitApp 1
        if action = "launch-advancedmd" && (Steps[1][1] != "Open"
            || Steps[1][2] != AMDStartupUrl() || Steps.Length != 2)
            ExitApp 1
    }
    ExitApp 0
}
if A_Args.Length < 2 || !RegExMatch(A_Args[1], "^\d+$") || !HelperActions.Has(A_Args[2])
    ExitApp 2
if A_Args[2] = "workspace-start" {
    if A_Args.Length != 3 || !RegExMatch(A_Args[3], "^\d{1,2}$") || Integer(A_Args[3]) > 31
        ExitApp 2
    WorkspaceMask := Integer(A_Args[3])
} else if A_Args.Length != 2
    ExitApp 2
TargetHwnd := Integer(A_Args[1])
mutex := DllCall("CreateMutexW", "ptr", 0, "int", 1,
    "str", HelperMutexName(A_Args[2]), "ptr")
if !mutex || A_LastError = 183 {
    if mutex
        DllCall("CloseHandle", "ptr", mutex)
    TrayTip A_Args[2] = "workspace-start" ? "Start my day is already running." : "Another automation is running.", "Trigger Search"
    ExitApp 3
}
try {
    if RequiresOriginWindow(A_Args[2])
        CheckTarget()
    HelperActions[A_Args[2]].Call()
} catch as problem {
    ; Fixed error messages only; no window titles or clipboard contents are logged.
    MsgBox problem.Message, "Trigger Search 0.16.26 — " A_Args[2]
} finally {
    DllCall("CloseHandle", "ptr", mutex)
}
ExitApp
#HotIf !DryRun
Esc::ExitApp
#HotIf

CheckTarget() {
    global DryRun, TargetHwnd
    if !DryRun && (!TargetHwnd || !WinActive("ahk_id " TargetHwnd))
        throw Error("Automation stopped because its target window lost focus. Review the form before retrying.")
}
RequireEhr() {
    global DryRun, TargetHwnd
    CheckTarget()
    if DryRun
        return
    title := IniRead(A_AppData "\SheetAutocomplete\settings.ini", "advancedmd", "WindowTitle", "AdvancedMD")
    if title = "" || !InStr(WinGetTitle("ahk_id " TargetHwnd), title)
        throw Error("Activate the AdvancedMD form before running this action.")
}
S(value, mode := "Send") {
    global DryRun, Steps
    CheckTarget()
    if DryRun {
        Steps.Push([mode, value])
        return
    }
    if mode = "SendText"
        SendText value
    else if mode = "SendEvent"
        SendEvent value
    else
        Send value
}
PauseFor(value) {
    global DryRun
    if !DryRun
        Sleep value
}
ClickAt(x, y, mode := "Client") {
    global DryRun, Steps
    CheckTarget()
    if DryRun {
        Steps.Push(["Click", x, y])
        return
    }
    CoordMode "Mouse", mode
    Click x, y
}
OpenUrl(url, title := "", chrome := false) {
    global DryRun, Steps, TargetHwnd
    if DryRun {
        Steps.Push(["Open", url])
        return
    }
    Run chrome ? 'chrome.exe "' url '"' : url
    if title != "" {
        if !WinWait(title, , 20)
            throw Error("The requested application did not open.")
        WinActivate title
        if !WinWaitActive(title, , 5)
            throw Error("Could not activate the requested application.")
        TargetHwnd := WinExist("A")
    }
}
ConfigValue(key, prompt) {
    global DryRun
    if DryRun
        return "TEST"
    path := A_AppData "\SheetAutocomplete\settings.ini"
    value := IniRead(path, "workflow-config", key, "")
    if value = "" {
        result := InputBox(prompt "`nSaved only on this Dell.", "Trigger Search setup")
        if result.Result != "OK" || Trim(result.Value) = ""
            throw Error("Setup cancelled. No workflow was run.")
        value := result.Value
        IniWrite value, path, "workflow-config", key
    }
    return value
}
Initials() {
    S "nat"
    S "{Enter}"
}
ChargeSlip() {
    RequireEhr()
    S "{Tab 11}"
    PauseFor 300
    S "{Enter}"
    PauseFor 300
    S "nat"
    PauseFor 300
    S "{Tab 2}"
    PauseFor 300
    S "{Enter}"
}
Timestamp() {
    S "{Enter 2}"
    PauseFor 80
    S "{Up 2}"
    PauseFor 80
    S FormatTime(, "dd MMM yyyy")
    S "{Enter}"
}
MseEntries() {
    return ["Euthymic", "Appropriate", "Well-groomed, neat", "Normal, steady",
        "Alert and oriented x4", "Normal rate, volume, and rhythm", "Fluent, intact",
        "Intact", "Linear, logical, goal-oriented", "Grossly intact", "None endorsed",
        "Average, consistent with educational level", "Sufficient for conversation", "Fair to Good"]
}
Mse() {
    RequireEhr()
    entries := MseEntries()
    for index, text in entries {
        S text, "SendEvent"
        if index < entries.Length {
            PauseFor 150
            S "{Tab 2}", "SendEvent"
            PauseFor 150
        }
    }
}
MseFast() {
    RequireEhr()
    entries := MseEntries()
    for index, text in entries
        S text (index < entries.Length ? "{Tab 2}" : ""), "SendEvent"
}
FollowUpMse() {
    RequireEhr()
    S "Euthymic", "SendText"
    PauseFor 150
    S "{Tab 4}"
    PauseFor 150
    S "Appropriate", "SendText"
}
Sid() {
    RequireEhr()
    S "{Tab 21}"
    PauseFor 150
    S "{Enter}"
    PauseFor 150
    S "{Tab 9}"
    PauseFor 150
    S "SID", "SendText"
    PauseFor 150
    S "{Up}"
    PauseFor 100
    S "{Enter}"
}
PlanNavigation() {
    RequireEhr()
    S "{Tab 17}"
    PauseFor 100
    S "^{Home}"
}
MseNavigation() {
    RequireEhr()
    ClickAt 100, 150
    PauseFor 500
    Loop 31 {
        S "{Tab}", "SendEvent"
        PauseFor 150
    }
    PauseFor 300
    S "euthymic"
}
Hpi() {
    RequireEhr()
    ClickAt 0, 0
    ClickAt 506, 367
}
IsAMDChromeFrame(hwnd) {
    try return WinGetProcessName(hwnd) = "chrome.exe"
        && ChromeHasMainFrame(WinGetStyle(hwnd), DllCall("GetWindow", "ptr", hwnd, "uint", 4, "ptr"), WinGetExStyle(hwnd))
        && !RegExMatch(WinGetTitle(hwnd), "i)sharing (?:your |the )?(?:screen|window|tab|audio)")
    catch
        return false
}
AMDStartupUrl() {
    ; The public AdvancedMD SSO app accepts licensekey and forwards it to its
    ; SAML request. This is Nathan's office key, never a password/session token.
    return "https://login.advancedmd.com/?sso=1&licensekey=136732"
}
IsAdvancedMDLoginTitle(title) {
    return !!RegExMatch(title, "i)(?:Login\s*\|\s*AdvancedMD|AdvancedMD.*(?:Login|Sign[ -]?in)|(?:Login|Sign[ -]?in).*AdvancedMD)")
}
RememberAdvancedMDWindow(hwnd) {
    if !hwnd || !WinExist(hwnd) || WinGetProcessName(hwnd) != "chrome.exe"
        return
    path := A_AppData "\SheetAutocomplete\settings.ini"
    IniWrite hwnd, path, "advancedmd", "managedWindowHwnd"
    IniWrite WinGetPID(hwnd), path, "advancedmd", "managedWindowPid"
}
CachedAdvancedMDWindow() {
    path := A_AppData "\SheetAutocomplete\settings.ini"
    hwnd := IniRead(path, "advancedmd", "managedWindowHwnd", "0")
    pid := IniRead(path, "advancedmd", "managedWindowPid", "0")
    if !RegExMatch(hwnd, "^\d+$") || !RegExMatch(pid, "^\d+$") || !Integer(hwnd)
        return 0
    hwnd := Integer(hwnd)
    try {
        if WinExist(hwnd) && WinGetPID(hwnd) = Integer(pid) && IsAMDChromeFrame(hwnd) {
            title := WinGetTitle(hwnd)
            ; Reuse an identified AMD window or its ongoing Microsoft sign-in,
            ; but never hijack a cached handle now showing general browsing.
            if InStr(title, "AdvancedMD", false)
                || RegExMatch(title, "i)^(?:Sign in(?: to your account)?|Microsoft account|Microsoft Sign[ -]?in)(?:\s*[-|–—].*)?$")
                return hwnd
        }
    }
    return 0
}
ExistingAdvancedMDSessionWindow() {
    ; EHR takes precedence when login redirects have left multiple windows.
    if ehr := ExistingAdvancedMDEhrWindow()
        return ehr
    if cached := CachedAdvancedMDWindow()
        return cached
    for hwnd in WinGetList("ahk_exe chrome.exe") {
        try {
            if IsAMDChromeFrame(hwnd) && InStr(WinGetTitle(hwnd), "AdvancedMD", false)
                return hwnd
        }
    }
    return 0
}
LaunchAdvancedMD() {
    global DryRun, Steps, TargetHwnd
    url := AMDStartupUrl()
    if DryRun {
        Steps.Push(["Open", url])
        PositionAdvancedMD()
        return
    }
    existing := ExistingAdvancedMDSessionWindow()
    if existing {
        TargetHwnd := existing
        if IsAdvancedMDLoginTitle(WinGetTitle(existing)) && !CachedAdvancedMDWindow() {
            ; Upgrade one existing login page once, rather than spawning another.
            ; Navigate the browser address bar in this exact identified window;
            ; never type digits into an assumed form field or clinical page.
            WinActivate existing
            if !WinWaitActive(existing, , 5)
                throw Error("Could not activate the existing AdvancedMD login window.")
            if IsAdvancedMDLoginTitle(WinGetTitle(existing)) {
                CheckTarget()
                Send "^l"
                CheckTarget()
                SendText url
                CheckTarget()
                Send "{Enter}"
            }
        }
        RememberAdvancedMDWindow existing
        PositionAMDStartupWindow(existing)
        return
    }
    ; A dedicated window prevents replacing a general browsing tab. Never open
    ; another if an identified EHR, login, portal or cached SSO window exists.
    Run 'chrome.exe --new-window "' url '"'
    deadline := A_TickCount + 15000
    while A_TickCount < deadline {
        if hwnd := ExistingAdvancedMDSessionWindow() {
            TargetHwnd := hwnd
            RememberAdvancedMDWindow hwnd
            PositionAMDStartupWindow(hwnd)
            return
        }
        Sleep 200
    }
    throw Error("AdvancedMD was launched but its window could not be identified yet. Complete sign-in and retry Alt+A.")
}
PositionAMDStartupWindow(hwnd) {
    ; Login/SSO can still be loading. Arrange this pinned Chrome HWND without
    ; assuming it already has an EHR title, and without sending any form input.
    if !WinExist(hwnd) || WinGetProcessName(hwnd) != "chrome.exe"
        throw Error("The AdvancedMD startup window is no longer available.")
    PlaceWindowInBounds hwnd, HalfDisplayBounds(RightmostDisplay(DisplayWorkAreas()), "left")
    WinActivate hwnd
}
PlaceReadyAdvancedMD() {
    global DryRun, Steps, TargetHwnd
    if DryRun {
        Steps.Push(["PlaceAdvancedMD", "identified ready EHR only"])
        return
    }
    if !WinExist(TargetHwnd) || WinGetProcessName(TargetHwnd) != "chrome.exe"
        || !IsAdvancedMDEhrTitle(WinGetTitle(TargetHwnd))
        throw Error("The expected AdvancedMD EHR window is no longer available.")
    RememberAdvancedMDWindow TargetHwnd
    PositionAdvancedMD()
}
TestAMDStartup() {
    Assert AMDStartupUrl() = "https://login.advancedmd.com/?sso=1&licensekey=136732",
        "The office key must be provided through the vendor's SSO URL parameter."
    Assert IsAdvancedMDLoginTitle("Login | AdvancedMD - Google Chrome")
        && !IsAdvancedMDLoginTitle("AdvancedMD-EHR - Google Chrome")
        && !IsAdvancedMDLoginTitle("General browsing"),
        "Only a positively identified login page may be navigated to the startup URL."
}

IsAdvancedMDEhrTitle(title) {
    return !!RegExMatch(title, "i)AdvancedMD\s*[-–—]?\s*EHR\b")
}
ExistingAdvancedMDEhrWindow() {
    ; Only an actual EHR title counts; a login page still needs the login flow.
    for hwnd in WinGetList("ahk_exe chrome.exe") {
        try {
            if IsAMDChromeFrame(hwnd) && IsAdvancedMDEhrTitle(WinGetTitle(hwnd))
                return hwnd
        }
    }
    return 0
}

MorningStartup() {
    key := "136732"
    OpenUrl "https://login.advancedmd.com/?sso=1", "AdvancedMD", true
    global DryRun
    if !DryRun
        WinRestore "A"
    PauseFor 500
    S key, "SendText"
    S "{Enter}"
    PauseFor 5000
    CheckTarget()
    if !DryRun
        WinMaximize "A"
}
; Legacy clipboard workflow, retained as a reference; no shortcut dispatches it.
Blueprint() {
    OpenUrl "https://clinician.blueprint.ai/sessions", "Blueprint"
    PauseFor 4000
    S "{Tab 2}"
    PauseFor 300
    S "{Enter}"
    PauseFor 1000
    S "^v"
    PauseFor 1000
    S "{Down}"
    PauseFor 300
    S "{Enter}"
    PauseFor 1000
    S "{Tab 4}"
    PauseFor 500
    S "{Enter}"
    PauseFor 500
    S "{Enter}"
}
; The chart is already selected by the clinician. No clipboard, directory,
; PowerShell, or chart navigation is involved in this shortcut.
BlueprintChartTelehealth() {
    global DryRun, Steps, TargetHwnd
    if DryRun {
        BlueprintChartKeys((keys) => Steps.Push(["Send", keys]), (name) => Steps.Push(["VerifyFocus", name]))
        Steps.Push(["Select", "Telehealth"], ["Verify", "Share telehealth audio + begin recording"])
        BlueprintOpenSharePicker((keys) => Steps.Push(["Send", keys]),
            (name) => Steps.Push(["VerifyFocus", name]), () => false)
        BlueprintPickerKeys((stage, keys) => Steps.Push(["Picker key", keys]),
            () => Steps.Push(["Check focus", "System audio"]),
            () => Steps.Push(["Checked Enter", "Share"]))
        return
    }
    if A_PtrSize != 8 || !WinActive("ahk_class Chrome_WidgetWin_1 ahk_exe chrome.exe ahk_id " TargetHwnd) {
        ToolTip "Open the correct patient chart in Chrome before using Alt+B.", 16, 16
        Sleep 4000
        ToolTip
        return
    }
    label := "Blueprint in Chrome"
    try {
        uia := ComObject("{FF48DBA4-60EF-4201-AA87-54103EEF594E}", "{30CBE57D-D9D0-452A-AB13-7AC5AC4825EE}")
        rootPtr := 0
        ComCall 6, uia, "ptr", TargetHwnd, "ptr*", &rootPtr ; ElementFromHandle
        if !rootPtr
            throw Error("Expected Blueprint control unavailable.")
        root := ComValue(13, rootPtr, 1)
        label := "verifying the active Blueprint tab"
        addressCondition := BlueprintUiaCondition(uia, 30005, "Address and search bar")
        deadline := A_TickCount + 2200
        verifiedOrigin := false
        while A_TickCount < deadline {
            CheckTarget()
            if BlueprintChartOrigin(root, addressCondition) {
                verifiedOrigin := true
                break
            }
            Sleep 125
        }
        if !verifiedOrigin
            throw Error("Active Blueprint tab was not verified.")
        label := "moving from Search to New appointment"
        BlueprintChartKeys(
            (keys) => BlueprintChartSend(root, addressCondition, keys),
            (name) => BlueprintChartCheckFocus(uia, name, &label))
        label := "choosing Telehealth"
        BlueprintChartStep(uia, root, "Telehealth", true, &label)
        BlueprintShowStep(&label, "waiting for the telehealth audio button")
        Sleep 650
        BlueprintChartStep(uia, root, "Share telehealth audio + begin recording", false, &label)
        BlueprintOpenSharePicker(
            (keys) => BlueprintAudioKeys(root, addressCondition, keys, &label),
            (name) => BlueprintChartCheckFocus(uia, name, &label),
            () => BlueprintChartFocusMatches(uia, "Share telehealth audio + begin recording"))
        BlueprintShowStep(&label, "waiting for Chrome’s sharing picker")
        picker := 0
        deadline := A_TickCount + 7000
        seenChrome := false
        while A_TickCount < deadline && !picker {
            hwnd := BlueprintPickerOwner()
            if hwnd {
                seenChrome := true
                try picker := BlueprintFindSharePicker(uia)
            }
            if !picker
                Sleep 200
        }
        if !picker {
            label := seenChrome ? "finding the Chrome picker controls" : "waiting for the original Chrome window"
            throw Error("Chrome picker was not verified.")
        }
        BlueprintPickerKeys(
            (stage, keys) => BlueprintPickerSend(hwnd, stage, keys, &label),
            () => BlueprintCheckAudioFocus(uia, picker, hwnd, &label),
            () => BlueprintSubmitShare(uia, picker, hwnd, &label))
    } catch {
        ToolTip "Blueprint stopped at: " label ". Check Blueprint before retrying.", 16, 16
        Sleep 8000
    } finally {
        ToolTip
    }
}

BlueprintOpenSharePicker(sendKeys, verifyFocus, alreadyFocused) {
    if !alreadyFocused.Call()
        sendKeys.Call("{Tab 3}")
    verifyFocus.Call("Share telehealth audio + begin recording")
    sendKeys.Call("{Enter}")
}

BlueprintPickerKeys(sendKeys, shouldToggleAudio, share) {
    sendKeys.Call("first two tabs in Chrome’s picker", "{Tab 2}")
    sendKeys.Call("tabbing to system audio", "{Tab}")
    if shouldToggleAudio.Call()
        sendKeys.Call("turning on system audio", "{Space}")
    sendKeys.Call("tabbing to Share", "{Tab}")
    share.Call()
}

BlueprintShowStep(&label, stage) {
    label := stage
    ToolTip "Alt+B: " stage, 16, 16
}

BlueprintAudioKeys(root, addressCondition, keys, &label) {
    if keys = "{Tab 3}" {
        BlueprintShowStep(&label, "tabbing to the telehealth audio button")
        Loop 3 {
            BlueprintChartSend(root, addressCondition, "{Tab}")
            Sleep 350
        }
    } else {
        BlueprintShowStep(&label, "opening Chrome’s sharing picker")
        BlueprintChartSend(root, addressCondition, keys)
    }
}

BlueprintPickerSend(hwnd, stage, keys, &label) {
    BlueprintShowStep(&label, stage)
    count := keys = "{Tab 2}" ? 2 : 1
    key := count = 2 ? "{Tab}" : keys
    Loop count {
        if BlueprintPickerOwner() != hwnd
            throw Error("Chrome picker lost focus.")
        SendEvent key
        Sleep 450
    }
}

BlueprintPickerOwner() {
    global TargetHwnd
    hwnd := DllCall("GetForegroundWindow", "ptr")
    if !hwnd || !TargetHwnd
        return 0
    if hwnd != TargetHwnd {
        targetOwner := DllCall("GetAncestor", "ptr", TargetHwnd, "uint", 3, "ptr")
        if !targetOwner || DllCall("GetAncestor", "ptr", hwnd, "uint", 3, "ptr") != targetOwner
            return 0
    }
    if WinGetPID("ahk_id " hwnd) != WinGetPID("ahk_id " TargetHwnd)
        return 0
    return hwnd
}

BlueprintFindSharePicker(uia) {
    ; Start at the current native focus, not a localized or origin-dependent title.
    p := 0, w := 0
    ComCall 8, uia, "ptr*", &p ; GetFocusedElement
    if !p
        return 0
    candidate := ComValue(13, p, 1)
    if !BlueprintPickerIsNative(uia, candidate)
        return 0
    ComCall 16, uia, "ptr*", &w ; RawViewWalker
    if !w
        return 0
    walker := ComValue(13, w, 1)
    Loop 12 {
        role := 0
        ComCall 21, candidate, "int*", &role
        if role = 50030
            return 0
        if A_Index > 1 && BlueprintPickerControlsMatch(uia, candidate)
            return candidate
        p := 0
        ComCall 3, walker, "ptr", candidate, "ptr*", &p ; GetParentElement
        if !p
            break
        candidate := ComValue(13, p, 1)
    }
    return 0
}

BlueprintPickerControlsMatch(uia, picker) {
    ; Share can be disabled until a screen is chosen. Its presence and the
    ; other controls identify the dialog; the final action checks enabledness.
    return !!BlueprintFindPickerControl(uia, picker, "Entire screen", false)
        && !!BlueprintFindPickerControl(uia, picker, "Cancel", false)
        && !!BlueprintFindPickerControl(uia, picker, "Share", false)
        && (!!BlueprintFindPickerControl(uia, picker, "Window", false)
            || !!BlueprintFindPickerControl(uia, picker, "Chrome Tab", false))
}

BlueprintPickerName(element) {
    b := 0
    try {
        ComCall 23, element, "ptr*", &b
        return b ? StrGet(b, "UTF-16") : ""
    } finally {
        if b
            DllCall "oleaut32\SysFreeString", "ptr", b
    }
}

BlueprintPickerIsNative(uia, element) {
    w := 0
    ComCall 16, uia, "ptr*", &w
    if !w
        return false
    walker := ComValue(13, w, 1)
    Loop 20 {
        role := 0
        ComCall 21, element, "int*", &role
        if role = 50030 ; Document: never act on a page-rendered imitation.
            return false
        p := 0
        ComCall 3, walker, "ptr", element, "ptr*", &p
        if !p
            return true
        element := ComValue(13, p, 1)
    }
    return false
}

BlueprintFindPickerControl(uia, picker, name, enabled := true) {
    names := name = "System audio"
        ? ["Share with system audio", "Also share system audio", "Share system audio", "Also share all audio output"]
        : [name]
    roles := (name = "Share" || name = "Cancel") ? [50000]
        : [50000, 50002, 50007, 50013, 50019, 50025, 50026]
    matches := []
    for text in names {
        condition := BlueprintUiaCondition(uia, 30005, text)
        for item in BlueprintUiaFind(picker, condition, roles, enabled)
            if BlueprintPickerIsNative(uia, item)
                matches.Push(item)
    }
    return matches.Length = 1 ? matches[1] : 0
}

BlueprintPickerPattern(uia, picker, name) {
    control := BlueprintFindPickerControl(uia, picker, name)
    if !control
        return 0
    if name = "System audio"
        return BlueprintUiaPattern(control, 10015, "{94CF8058-9B8D-4AB9-8BFD-4CD0A33C8C70}")
    return BlueprintUiaPattern(control, 10010, "{A8EFA66A-0FDA-421A-9194-38021F3578EA}")
}

BlueprintPickerChoiceOn(pattern, name) {
    if !pattern
        return false
    state := 0
    index := name = "System audio" ? 4 : 6
    ComCall index, pattern, "int*", &state
    return state = 1
}

BlueprintPickerHasFocus(uia, expected) {
    p := 0
    ComCall 8, uia, "ptr*", &p
    if !p || !expected {
        if p
            ObjRelease(p)
        return false
    }
    focused := ComValue(13, p, 1)
    same := 0
    ComCall 3, uia, "ptr", expected, "ptr", focused, "int*", &same
    return same = 1
}

BlueprintCheckAudioFocus(uia, picker, hwnd, &label) {
    BlueprintShowStep(&label, "checking focus on the system audio control")
    if BlueprintPickerOwner() != hwnd
        throw Error("Chrome picker lost focus.")
    audio := BlueprintFindPickerControl(uia, picker, "System audio")
    if !BlueprintPickerHasFocus(uia, audio)
        throw Error("System audio is not focused.")
    pattern := BlueprintPickerPattern(uia, picker, "System audio")
    if !pattern {
        label := "reading whether system audio is on"
        throw Error("System audio state is unavailable.")
    }
    ; Space toggles the focused checkbox without invoking a dialog default.
    return !BlueprintPickerChoiceOn(pattern, "System audio")
}

BlueprintSubmitShare(uia, picker, hwnd, &label) {
    BlueprintShowStep(&label, "rechecking Screen 1 and system audio before Share")
    if BlueprintPickerOwner() != hwnd || !BlueprintPickerControlsMatch(uia, picker)
        throw Error("Chrome picker changed.")
    for name in ["Entire screen", "Screen 1", "System audio"] {
        label := "verifying " name " before the final Enter"
        if !BlueprintPickerChoiceOn(BlueprintPickerPattern(uia, picker, name), name)
            throw Error("Required Chrome picker choice was not verified.")
    }
    BlueprintShowStep(&label, "checking focus on Share before the final Enter")
    share := BlueprintFindPickerControl(uia, picker, "Share")
    if !BlueprintPickerHasFocus(uia, share) || BlueprintPickerOwner() != hwnd
        throw Error("Share is not focused.")
    label := "sending the final Enter to Share"
    SendEvent "{Enter}"
}

BlueprintChartKeys(sendKeys, verifyFocus) {
    ; The clinician has just selected the chart in Search. Tabbing is
    ; harmless; verify the focused control before sending either action key.
    sendKeys.Call("{Tab 4}")
    verifyFocus.Call("New appointment")
    sendKeys.Call("{Down}")
    verifyFocus.Call("Record live appointment")
    sendKeys.Call("{Enter}")
}

BlueprintChartSend(root, addressCondition, keys) {
    CheckTarget()
    if !BlueprintChartOrigin(root, addressCondition)
        throw Error("Blueprint origin changed.")
    SetKeyDelay 90, 20
    S keys, "SendEvent"
    Sleep 120
}

BlueprintChartCheckFocus(uia, expected, &label) {
    label := "checking keyboard focus on " expected
    deadline := A_TickCount + 1500
    while A_TickCount < deadline {
        CheckTarget()
        if BlueprintChartFocusMatches(uia, expected)
            return
        Sleep 90
    }
    throw Error("Expected Blueprint keyboard focus not found.")
}

BlueprintChartFocusMatches(uia, expected) {
    CheckTarget()
    p := 0
    ComCall 8, uia, "ptr*", &p
    if !p
        return false
    item := ComValue(13, p, 1)
    role := 0
    ComCall 21, item, "int*", &role
    return (role = 50000 || role = 50011 || role = 50031 || role = 50005)
        && StrCompare(Trim(BlueprintPickerName(item)), expected, false) = 0
}

BlueprintChartStep(uia, root, name, activate, &label) {
    label := name
    deadline := A_TickCount + 5500
    nameCondition := BlueprintUiaCondition(uia, 30005, name)
    addressCondition := BlueprintUiaCondition(uia, 30005, "Address and search bar")
    inpatientCondition := BlueprintUiaCondition(uia, 30005, "In-person")
    alternateInPerson := BlueprintUiaCondition(uia, 30005, "In person")
    actionRoles := [50000, 50005, 50007, 50013, 50019, 50031]
    labelRoles := [50020, 50025, 50026, 50033]
    while A_TickCount < deadline {
        CheckTarget()
        if !BlueprintChartOrigin(root, addressCondition) {
            Sleep 125
            continue
        }
        ; Only look for Telehealth once its sibling mode is visible.
        if !activate || BlueprintUiaFind(root, inpatientCondition, actionRoles).Length
            || BlueprintUiaFind(root, inpatientCondition, labelRoles).Length
            || BlueprintUiaFind(root, alternateInPerson, actionRoles).Length
            || BlueprintUiaFind(root, alternateInPerson, labelRoles).Length {
            matches := BlueprintUiaFind(root, nameCondition, actionRoles)
            if !matches.Length
                matches := BlueprintUiaFind(root, nameCondition, labelRoles)
            if matches.Length > 1
                throw Error("Expected Blueprint control unavailable.")
            if matches.Length = 1 {
                if !activate
                    return
                CheckTarget()
                if !BlueprintChartOrigin(root, addressCondition)
                    throw Error("Expected Blueprint control unavailable.")
                CheckTarget()
                label := "selecting the Telehealth text"
                BlueprintChooseMode(uia, root, addressCondition, matches[1])
                return
            }
        }
        Sleep 125
    }
    throw Error("Expected Blueprint control unavailable.")
}

BlueprintChooseMode(uia, root, addressCondition, control) {
    walkerPtr := 0
    ComCall 16, uia, "ptr*", &walkerPtr ; RawViewWalker
    walker := walkerPtr ? ComValue(13, walkerPtr, 1) : 0
    ; The live label is a paragraph inside the option, not the button itself.
    anchor := control
    Loop 4 {
        role := 0
        ComCall 21, control, "int*", &role
        if role = 50000 || role = 50005 || role = 50007 || role = 50013 || role = 50019 || role = 50031 {
            if !BlueprintChartOrigin(root, addressCondition)
                break
            CheckTarget()
            pattern := BlueprintUiaPattern(control, 10000, "{FB377FBE-8EA6-46D5-9C73-6499642D3059}")
            if pattern {
                ComCall 3, pattern
                return
            }
            pattern := BlueprintUiaPattern(control, 10010, "{A8EFA66A-0FDA-421A-9194-38021F3578EA}")
            if pattern {
                selected := 0
                ComCall 6, pattern, "int*", &selected
                if !selected
                    ComCall 3, pattern
                return
            }
            break
        }
        if !walker || (role != 50020 && role != 50025 && role != 50026 && role != 50033)
            break
        parent := 0
        ComCall 3, walker, "ptr", control, "ptr*", &parent ; GetParentElement
        if !parent
            break
        control := ComValue(13, parent, 1)
    }
    ; If Chrome does not expose Invoke on the card, hit-test the exact
    ; Telehealth paragraph and click only if that same element owns the point.
    BlueprintClickModeText(uia, root, addressCondition, anchor)
}

BlueprintClickModeText(uia, root, addressCondition, labelElement) {
    point := Buffer(8, 0)
    clickable := 0
    try ComCall 84, labelElement, "ptr", point, "int*", &clickable ; GetClickablePoint
    if !clickable {
        rect := Buffer(16, 0)
        ComCall 43, labelElement, "ptr", rect ; CurrentBoundingRectangle
        left := NumGet(rect, 0, "int"), top := NumGet(rect, 4, "int")
        right := NumGet(rect, 8, "int"), bottom := NumGet(rect, 12, "int")
        if right <= left || bottom <= top
            throw Error("Telehealth text has no clickable area.")
        NumPut "int", left + (right - left) // 2, "int", top + (bottom - top) // 2, point
    }
    x := NumGet(point, 0, "int"), y := NumGet(point, 4, "int")
    CheckTarget()
    if !BlueprintChartOrigin(root, addressCondition)
        throw Error("Blueprint origin changed.")
    hitPtr := 0
    ComCall 7, uia, "int64", NumGet(point, 0, "int64"), "ptr*", &hitPtr ; ElementFromPoint, x64 POINT
    if !hitPtr
        throw Error("Telehealth text was not under the click point.")
    hit := ComValue(13, hitPtr, 1), same := 0
    ComCall 3, uia, "ptr", labelElement, "ptr", hit, "int*", &same ; CompareElements
    if !same
        throw Error("Telehealth text was not under the click point.")
    CheckTarget()
    CoordMode "Mouse", "Screen"
    Click x, y
}

BlueprintUiaCondition(uia, propertyId, value) {
    ; On Windows x64 the native ABI passes the 24-byte VARIANT by address.
    variant := Buffer(24, 0)
    bstr := 0
    if Type(value) = "String" {
        bstr := DllCall("oleaut32\SysAllocString", "wstr", value, "ptr")
        if !bstr
            throw Error("Expected Blueprint control unavailable.")
        NumPut "ushort", 8, variant
        NumPut "ptr", bstr, variant, 8
    } else {
        NumPut "ushort", 3, variant
        NumPut "int", value, variant, 8
    }
    result := 0
    try {
        ComCall 24, uia, "int", propertyId, "ptr", variant, "int", bstr ? 1 : 0, "ptr*", &result ; CreatePropertyConditionEx
        if !result
            throw Error("Expected Blueprint control unavailable.")
        return ComValue(13, result, 1)
    } finally {
        if bstr
            DllCall "oleaut32\SysFreeString", "ptr", bstr
    }
}

BlueprintUiaFind(parent, condition, roles, requireEnabled := true) {
    collection := 0
    ComCall 6, parent, "int", 4, "ptr", condition, "ptr*", &collection ; FindAll(Descendants)
    matches := []
    if !collection
        return matches
    items := ComValue(13, collection, 1)
    length := 0
    ComCall 3, items, "int*", &length
    if length > 30
        throw Error("Expected Blueprint control unavailable.")
    Loop length {
        element := 0
        ComCall 4, items, "int", A_Index - 1, "ptr*", &element
        if !element
            continue
        item := ComValue(13, element, 1)
        offscreen := 1, enabled := 0, role := 0
        ComCall 38, item, "int*", &offscreen
        ComCall 21, item, "int*", &role
        ComCall 28, item, "int*", &enabled
        if offscreen || (requireEnabled && !enabled)
            continue
        for expected in roles {
            if role = expected {
                matches.Push(item)
                break
            }
        }
    }
    return matches
}

BlueprintUiaPattern(element, id, iid) {
    guid := Buffer(16)
    if DllCall("ole32\CLSIDFromString", "wstr", iid, "ptr", guid, "int") != 0
        throw Error("Expected Blueprint control unavailable.")
    p := 0
    try ComCall 14, element, "int", id, "ptr", guid, "ptr*", &p ; GetCurrentPatternAs
    return p ? ComValue(13, p, 1) : 0
}

BlueprintChartOrigin(root, condition) {
    addresses := BlueprintUiaFind(root, condition, [50004])
    if addresses.Length != 1
        return false
    address := addresses[1]
    focused := 1
    ComCall 26, address, "int*", &focused
    if focused
        return false
    value := BlueprintUiaPattern(address, 10002, "{A94CD8B1-0844-4CD6-9D2D-640537AB39E9}")
    if !value
        return false
    bstr := 0
    try {
        ComCall 4, value, "ptr*", &bstr ; IUIAutomationValuePattern.CurrentValue
        return bstr && BlueprintChartAddressAllowed(StrGet(bstr, "UTF-16"))
    } finally {
        if bstr
            DllCall "oleaut32\SysFreeString", "ptr", bstr
    }
}

BlueprintChartAddressAllowed(address) {
    return RegExMatch(address, "i)^(?:https://)?clinician[.]blueprint[.]ai(?:/[^\s]*)?$")
        && !RegExMatch(address, "i)^(?:https://)?clinician[.]blueprint[.]ai/(?:login|signup|forgot-password)(?:[/?#]|$)")
}

ItTicket() {
    key := ConfigValue("TicketOfficeKey", "Enter the office key label used on IT tickets.")
    OpenUrl "https://sdpondemand.manageengine.com/app/itdesk/ui/requests/add?reqTemplate=151650000001347089", "ManageEngine"
    PauseFor 4000
    S "{Tab 6}"
    PauseFor 600
    S "^a{Backspace}IT Help"
    PauseFor 600
    S "{Tab}"
    S "AdvancedMD"
    PauseFor 1000
    S "{Enter}"
    PauseFor 500
    S "{Tab}"
    S "EHR"
    PauseFor 1000
    S "{Enter}"
    PauseFor 500
    S "{Tab 3}"
    S key, "SendText"
    PauseFor 1000
    S "{Enter}"
    PauseFor 500
    S "{Esc}"
    PauseFor 300
    S "{Tab}"
    PauseFor 500
    S "Central"
    PauseFor 1200
    S "{Down}{Enter}"
    S "{Tab 2}"
    PauseFor 100
    S "+{Tab}"
}
ScheduleEmail() {
    global DryRun
    if !DryRun && !DllCall("IsClipboardFormatAvailable", "UInt", 2)
        throw Error("No clipboard image is available. Take the schedule snip first.")
    recipient := ConfigValue("ScheduleRecipients", "Enter schedule email recipients, separated by commas.")
    OpenUrl "https://mail.google.com/mail/u/0/#inbox", "Gmail", true
    PauseFor 5000
    ClickAt 2050, 170, "Screen"
    PauseFor 3000
    ClickAt 2550, 405, "Screen"
    PauseFor 800
    S recipient, "SendText"
    PauseFor 1000
    S "{Tab 2}"
    PauseFor 700
    S "Next Day of Work", "SendText"
    PauseFor 1000
    S "{Tab}"
    PauseFor 1200
    S "^v"
    ; Compose only. The original script does not send the message.
}
Espanso() {
    S "^{Space}"
}
CopyBack() {
    global DryRun, TargetHwnd
    S "^a"
    PauseFor 100
    S "^c"
    if !DryRun {
        if !ClipWait(1)
            throw Error("Copy did not complete.")
    }
    S "!{Tab}"
    PauseFor 600
    if !DryRun
        TargetHwnd := WinExist("A")
    S "/"
    PauseFor 100
    S "{Backspace}"
    PauseFor 150
    S "^v"
}

LeftmostDisplay(areas) {
    destination := areas[1]
    for area in areas {
        if area.Left < destination.Left
            destination := area
    }
    return destination
}

RightmostDisplay(areas) {
    destination := areas[1]
    for area in areas
        if area.Left > destination.Left
            destination := area
    return destination
}
DisplayWorkAreas() {
    areas := []
    Loop MonitorGetCount() {
        MonitorGetWorkArea A_Index, &left, &top, &right, &bottom
        areas.Push({Left: left, Top: top, Right: right, Bottom: bottom})
    }
    return areas
}
HalfDisplayBounds(area, side) {
    ; Use work areas, not monitor numbers or primary-display assumptions.
    leftWidth := Floor((area.Right - area.Left) / 2)
    x := side = "left" ? area.Left : area.Left + leftWidth
    return {X: x, Y: area.Top,
        Width: side = "left" ? leftWidth : area.Right - x,
        Height: area.Bottom - area.Top}
}
PlaceWindowInBounds(hwnd, bounds) {
    if !WinExist(hwnd)
        throw Error("The application window is no longer available for placement.")
    if !DllCall("IsWindowVisible", "ptr", hwnd)
        WinShow hwnd
    if WinGetMinMax(hwnd) != 0
        WinRestore hwnd
    Sleep 120
    WinMove bounds.X, bounds.Y, bounds.Width, bounds.Height, hwnd
    ; A cross-monitor DPI change may resize the window once during transfer.
    ; Apply the same rectangle again after that change settles; no polling loop.
    Sleep 150
    WinMove bounds.X, bounds.Y, bounds.Width, bounds.Height, hwnd
}
PositionAdvancedMD() {
    global DryRun, Steps, TargetHwnd
    if DryRun {
        Steps.Push(["PlaceAdvancedMD", "right display, left half"])
        return
    }
    RequireAMDWindowExists()
    area := RightmostDisplay(DisplayWorkAreas())
    PlaceWindowInBounds TargetHwnd, HalfDisplayBounds(area, "left")
}
TestWorkspaceBounds(includeGui := false) {
    areas := [{Left: 0, Top: 40, Right: 2560, Bottom: 1400},
        {Left: -1920, Top: -100, Right: 0, Bottom: 940}]
    amd := HalfDisplayBounds(RightmostDisplay(areas), "left")
    zoom := HalfDisplayBounds(LeftmostDisplay(areas), "right")
    if amd.X != 0 || amd.Y != 40 || amd.Width != 1280 || amd.Height != 1360
        throw Error("AMD must occupy the left half of the rightmost work area.")
    if zoom.X != -960 || zoom.Y != -100 || zoom.Width != 960 || zoom.Height != 1040
        throw Error("Zoom must occupy the right half of the leftmost work area.")
    odd := {Left: -1001, Top: 0, Right: 0, Bottom: 800}
    left := HalfDisplayBounds(odd, "left"), right := HalfDisplayBounds(odd, "right")
    if left.Width + right.Width != 1001 || left.X + left.Width != right.X
        || right.X + right.Width != odd.Right
        throw Error("Odd monitor widths must leave no gap or lost pixel.")
    single := [{Left: 0, Top: 0, Right: 1920, Bottom: 1040}]
    if LeftmostDisplay(single) != RightmostDisplay(single)
        throw Error("A single display must safely provide both halves.")
    if !includeGui
        return
    ; A synthetic native window tests restore/placement without opening an app.
    fixture := Gui("+Resize", "Workspace geometry fixture")
    try {
        fixture.Show("w300 h200 NoActivate")
        MonitorGetWorkArea MonitorGetPrimary(), &l, &t, &r, &b
        bounds := HalfDisplayBounds({Left: l, Top: t, Right: r, Bottom: b}, "left")
        WinMaximize fixture.Hwnd
        PlaceWindowInBounds fixture.Hwnd, bounds
        WinGetPos &x, &y, &w, &h, fixture.Hwnd
        if WinGetMinMax(fixture.Hwnd) != 0 || x != bounds.X || y != bounds.Y
            || w != bounds.Width || h != bounds.Height
            throw Error("Native half-window placement must restore maximized windows and apply exact bounds.")
    } finally {
        fixture.Destroy()
    }
}

AdoptActiveAdvancedMDWindow() {
    global DryRun, TargetHwnd
    if DryRun
        return
    ; Login can redirect or open a popup. Prefer an identified active AMD window,
    ; then the original window, then an identified AMD Chrome window in Z-order.
    ; The screen move targets its HWND and does not need to steal keyboard focus.
    active := WinExist("A")
    if IsAdvancedMDWindow(active) {
        TargetHwnd := active
        return
    }
    if IsAdvancedMDWindow(TargetHwnd)
        return
    for hwnd in WinGetList("ahk_exe chrome.exe") {
        if IsAdvancedMDWindow(hwnd) {
            TargetHwnd := hwnd
            return
        }
    }
    throw Error("The AdvancedMD window could not be found after login.")
}

IsAdvancedMDWindow(hwnd) {
    if !hwnd || !WinExist("ahk_id " hwnd)
        return false
    expected := IniRead(A_AppData "\SheetAutocomplete\settings.ini", "advancedmd", "WindowTitle", "AdvancedMD")
    try return expected != "" && WinGetProcessName("ahk_id " hwnd) = "chrome.exe"
        && InStr(WinGetTitle("ahk_id " hwnd), expected)
    catch
        return false
}

RequireAMDWindowExists() {
    global TargetHwnd
    if !IsAdvancedMDWindow(TargetHwnd)
        throw Error("The AdvancedMD window is no longer available for the screen move.")
}

RequiresOriginWindow(action) {
    ; Opening AMD activates its own identified login window. The launcher may
    ; have started it from any application. Form-filling actions retain focus checks.
    return action != "launch-advancedmd" && action != "join-zoom"
        && action != "copilot" && action != "open-teams" && action != "workspace-start" && action != "close-apps" && action != "place-ready-amd"
        && action != "end-zoom" && action != "teams-call-clipboard"
}

JoinZoom(allowSetup := true) {
    global DryRun, Steps
    if DryRun {
        Steps.Push(["Zoom", "JoinAndPosition"])
        return
    }
    ; Do not terminate a live call just to resize it or start another meeting.
    meeting := FindZoomMeeting()
    if meeting {
        ; Alt+Z reapplies the chosen desk layout to an existing regular meeting.
        PositionZoomMeeting meeting
        return
    }
    url := LocalZoomMeetingUrl(allowSetup)
    Run url
    deadline := A_TickCount + 60000
    while A_TickCount < deadline {
        meeting := FindZoomMeeting()
        if meeting {
            PositionZoomMeeting meeting
            ; Close only identified home windows after the meeting exists.
            for hwnd in WinGetList("ahk_exe Zoom.exe") {
                if hwnd != meeting && RegExMatch(WinGetTitle("ahk_id " hwnd), "i)^(Zoom Workplace|Zoom Cloud Meetings)$")
                    try WinClose "ahk_id " hwnd
            }
            return
        }
        Sleep 300
    }
    throw Error("Zoom meeting window was not found within 60 seconds. Complete any browser Open Zoom or join prompt, then run Join Zoom again.")
}
LocalZoomMeetingUrl(allowSetup := true) {
    path := A_AppData "\SheetAutocomplete\settings.ini"
    value := Trim(IniRead(path, "workflow-config", "ZoomMeetingUrl", ""))
    if ValidZoomMeetingUrl(value)
        return value
    if !allowSetup
        throw Error("Configure the Zoom meeting link with Alt+Z before using Start my day.")
    result := InputBox("Paste your Zoom personal meeting link. It is saved only on this Dell, outside GitHub and the Sheet.",
        "Join Zoom - one-time setup", "w600 h160", value)
    if result.Result != "OK"
        throw Error("Zoom setup cancelled. No meeting was opened.")
    value := Trim(result.Value)
    if !ValidZoomMeetingUrl(value)
        throw Error("Use an HTTPS zoom.us /my/, /s/, or /j/ meeting link. Run Join Zoom again to correct it.")
    IniWrite value, path, "workflow-config", "ZoomMeetingUrl"
    return value
}
ValidZoomMeetingUrl(url) {
    return RegExMatch(url, 'i)^https://(?:[a-z0-9-]+\.)?zoom\.us/(?:[js]/[0-9]+|my/[a-z0-9._-]+)/?(?:\?[^" <>\r\n]*)?$') != 0
}
ZoomMeetingCandidate(title, className) {
    return className = "ZPContentViewWndClass" || RegExMatch(title, "i)Zoom (Meeting|Webinar)") != 0
}
FindZoomMeeting() {
    ; Zoom can hide the main meeting while its floating thumbnail is visible.
    ; Include that hidden main window so a refresh never starts a second call.
    previous := DetectHiddenWindows(true)
    try {
        for hwnd in WinGetList("ahk_exe Zoom.exe") {
            try {
                if ZoomMeetingCandidate(WinGetTitle(hwnd), WinGetClass(hwnd))
                    return hwnd
            }
        }
    } finally {
        DetectHiddenWindows previous
    }
    return 0
}
PositionZoomMeeting(hwnd) {
    if !WinExist(hwnd) || WinGetProcessName(hwnd) != "Zoom.exe"
        throw Error("The Zoom meeting window is no longer available.")
    area := LeftmostDisplay(DisplayWorkAreas())
    PlaceWindowInBounds hwnd, HalfDisplayBounds(area, "right")
    WinActivate hwnd
}
TestZoomPlacement() {
    if RequiresOriginWindow("join-zoom")
        throw Error("Join Zoom must not depend on the launcher's previous window.")
    if ZoomMeetingCandidate("Zoom Workplace", "HomeWindow") || !ZoomMeetingCandidate("Zoom Meeting", "MeetingWindow")
        throw Error("Zoom home must not be selected as the meeting window.")
    if !ValidZoomMeetingUrl("https://example.zoom.us/j/1234567890")
        || !ValidZoomMeetingUrl("https://example.zoom.us/my/example.user")
        || !ValidZoomMeetingUrl("https://zoom.us/my/example.user/?pwd=example")
        || ValidZoomMeetingUrl("https://example.com/j/123")
        || ValidZoomMeetingUrl("https://zoom.us.example.com/my/example.user")
        throw Error("Only Zoom meeting links may be launched.")
}


EndZoom() {
    global DryRun, Steps
    if DryRun {
        Steps.Push(["Close", "Zoom.exe only"])
        return
    }
    ; Preserve Nathan's original force-close behavior, but never the broad
    ; *Zoom* wildcard. Verify executable name on the SAME process handle used
    ; for termination so PID reuse cannot target an unrelated application.
    failures := 0
    service := ComObjGet("winmgmts:")
    for process in service.ExecQuery("SELECT ProcessId FROM Win32_Process WHERE Name='Zoom.exe'") {
        handle := DllCall("OpenProcess", "uint", 0x1001, "int", 0, "uint", process.ProcessId, "ptr")
        if !handle {
            if ProcessExist(process.ProcessId)
                failures += 1
            continue
        }
        try {
            capacity := 32768
            path := Buffer(capacity * 2)
            if !DllCall("QueryFullProcessImageNameW", "ptr", handle, "uint", 0, "ptr", path, "uint*", &capacity)
                failures += 1
            else if RegExMatch(StrGet(path, capacity, "UTF-16"), "i)\\Zoom\.exe$") {
                if !DllCall("TerminateProcess", "ptr", handle, "uint", 0)
                    failures += 1
            }
        } finally {
            DllCall("CloseHandle", "ptr", handle)
        }
    }
    if failures
        throw Error("Some Zoom processes could not be closed. Close Zoom normally; no other applications were stopped.")
}
ClipboardPhoneNumber(text) {
    ; Accept one phone number, not a note containing several numbers. Preserve
    ; the original script's 10-15 digit range and tel: default-app routing.
    text := Trim(text)
    if !RegExMatch(text, "^\+?[0-9() .-]+$")
        return ""
    digits := RegExReplace(text, "\D")
    return RegExMatch(digits, "^[0-9]{10,15}$") ? digits : ""
}
TeamsCallClipboard() {
    global DryRun, Steps
    if DryRun {
        Steps.Push(["Dial", "tel: validated clipboard number"])
        return
    }
    number := ClipboardPhoneNumber(A_Clipboard)
    if number = ""
        throw Error("Copy one phone number first (10-15 digits). Letters, extensions, and multiple numbers are not accepted.")
    ; Teams must be the Dell's default TEL handler, matching the working Raycast
    ; script. Do not log or save the clipboard or number, or launch a browser URL.
    Run "tel:" number
}
TestClipboardPhoneNumber() {
    if ClipboardPhoneNumber("(202) 555-0123") != "2025550123"
        || ClipboardPhoneNumber("+44 20 7946 0123") != "442079460123"
        || ClipboardPhoneNumber("123") != ""
        || ClipboardPhoneNumber("2025550123 2025550124") != ""
        || ClipboardPhoneNumber("Call patient 2025550123") != ""
        || ClipboardPhoneNumber("2025550123 ext 42") != ""
        throw Error("Clipboard calling must accept a single formatted number and reject notes, extensions, or multiple numbers.")
}

; Start my day reuses the individual app actions in a single temporary worker.
; The bitmask contains fixed local action flags, never executable Sheet content.
WorkspaceSteps() {
    return [
        {Id: "dell.launch-advancedmd", Name: "AdvancedMD", Flag: 1, Run: LaunchAdvancedMD},
        {Id: "dell.copilot", Name: "Copilot", Flag: 4, Run: Copilot.Bind(true)},
        {Id: "teams.open", Name: "Teams", Flag: 16, Run: OpenTeams.Bind(true)},
        {Id: "chrome.general", Name: "Chrome", Flag: 8, Run: WorkspaceChrome},
        {Id: "zoom.join", Name: "Zoom", Flag: 2, Run: JoinZoom.Bind(false)}
    ]
}
ExecuteWorkspaceSteps(mask, runner := 0) {
    results := {Completed: [], Failed: [], Skipped: []}
    for step in WorkspaceSteps() {
        if !(mask & step.Flag) {
            results.Skipped.Push(step.Name)
            continue
        }
        try {
            if runner
                runner.Call(step)
            else
                RunWorkspaceStep(step)
            results.Completed.Push(step.Name)
        } catch {
            ; Fixed application names only. Never log titles, URLs, credentials,
            ; clipboard contents or an exception that could contain private data.
            results.Failed.Push(step.Name)
        }
    }
    return results
}
RunWorkspaceStep(step) {
    global DryRun
    guard := 0, owned := false
    try {
        ; Take the clinical lock only during the AMD stage, so morning setup
        ; cannot overlap an active form macro and does not hold that lock for Zoom.
        if !DryRun && step.Id = "dell.launch-advancedmd" {
            guard := DllCall("CreateMutexW", "ptr", 0, "int", 1,
                "str", "Local\TriggerSearchAdvancedMD", "ptr")
            if !guard || A_LastError = 183
                throw Error("AdvancedMD is busy.")
            owned := true
        }
        step.Run.Call()
    } finally {
        if guard {
            if owned
                DllCall("ReleaseMutex", "ptr", guard)
            DllCall("CloseHandle", "ptr", guard)
        }
    }
}
StartDayWorkspace() {
    global WorkspaceMask, DryRun
    results := ExecuteWorkspaceSteps(WorkspaceMask)
    if DryRun
        return
    if !WorkspaceMask {
        TrayTip "No workspace applications are enabled in Automations.", "Trigger Search"
        return
    }
    message := "Workspace setup finished."
    if results.Failed.Length {
        names := ""
        for name in results.Failed
            names .= (names = "" ? "" : ", ") name
        message .= " Needs attention: " names ". Complete sign-in/join prompts, then retry Alt+L."
    } else
        message .= " Check any sign-in or Zoom join prompts."
    TrayTip message, "Trigger Search"
}
WorkspaceChrome() {
    global DryRun, Steps
    if DryRun {
        Steps.Push(["PlaceChrome", "right monitor, top-right quarter"])
        return
    }
    hwnd := FocusGeneralChrome(true)
    if !hwnd || !ChromeIsBrowsingHwnd(hwnd)
        throw Error("A general Chrome window was unavailable.")
    area := RightmostDisplay(DisplayWorkAreas())
    PlaceWindowInBounds hwnd, WorkspaceQuarterBounds(area, "top")
    WinActivate hwnd
}
WorkspaceQuarterBounds(area, side) {
    half := HalfDisplayBounds(area, "right")
    topHeight := Floor(half.Height / 2)
    y := side = "top" ? half.Y : half.Y + topHeight
    return {X: half.X, Y: y, Width: half.Width,
        Height: side = "top" ? topHeight : area.Bottom - y}
}
WorkspaceAppCandidate(application, process, title, style, owner, extendedStyle := 0) {
    if owner || (extendedStyle & 0x80) || !(style & 0x00040000) || !(style & 0x00080000)
        return false
    process := StrLower(process)
    if application = "copilot" {
        allowed := Map("chrome.exe", true, "msedge.exe", true, "msedgewebview2.exe", true,
            "copilot.exe", true, "m365copilot.exe", true, "microsoft.copilot.exe", true,
            "applicationframehost.exe", true)
        return allowed.Has(process) && !!RegExMatch(title, "i)\bCopilot\b")
            && !ChromeIsEhrTitle(title)
            && !RegExMatch(title, "i)(sharing (?:your |the )?(screen|window|tab|audio)|screen sharing)")
    }
    return application = "teams" && (process = "ms-teams.exe" || process = "teams.exe")
        && !!RegExMatch(title, "i)\bMicrosoft Teams\b")
        && !RegExMatch(title, "i)\b(?:meeting|call in progress|incoming call)\b")
}
FindWorkspaceApp(application) {
    processes := application = "copilot"
        ? ["M365Copilot.exe", "Microsoft.Copilot.exe", "Copilot.exe", "ApplicationFrameHost.exe",
            "chrome.exe", "msedge.exe", "msedgewebview2.exe"]
        : ["ms-teams.exe", "Teams.exe"]
    for process in processes {
        for hwnd in WinGetList("ahk_exe " process) {
            try {
                if WorkspaceAppCandidate(application, process, WinGetTitle(hwnd), WinGetStyle(hwnd),
                    DllCall("GetWindow", "ptr", hwnd, "uint", 4, "ptr"), WinGetExStyle(hwnd))
                    return hwnd
            }
        }
    }
    return 0
}
WaitWorkspaceApp(application, seconds := 15) {
    deadline := A_TickCount + seconds * 1000
    while A_TickCount < deadline {
        if hwnd := FindWorkspaceApp(application)
            return hwnd
        Sleep 250
    }
    throw Error("The application needs sign-in or did not expose its main window in time.")
}
Copilot(arrange := false) {
    global DryRun, Steps
    if DryRun {
        Steps.Push(["Copilot", arrange ? "left monitor, left half" : "focus or open"])
        return
    }
    hwnd := FindWorkspaceApp("copilot")
    if !hwnd {
        ; Use the existing business Copilot URL, not a consumer account or a
        ; new installation. App mode gives it a separate, reusable Chrome window.
        Run 'chrome.exe --app="https://m365.cloud.microsoft/chat"'
        hwnd := WaitWorkspaceApp("copilot")
    }
    if arrange
        PlaceWindowInBounds hwnd, HalfDisplayBounds(LeftmostDisplay(DisplayWorkAreas()), "left")
    WinActivate hwnd
}
OpenTeams(arrange := false) {
    global DryRun, Steps
    if DryRun {
        Steps.Push(["Teams", arrange ? "right monitor, bottom-right quarter" : "focus or open"])
        return
    }
    hwnd := FindWorkspaceApp("teams")
    if !hwnd {
        ; Windows resolves the installed Teams desktop app; do not hard-code a
        ; versioned WindowsApps path or initiate a call/meeting.
        Run "msteams:"
        hwnd := WaitWorkspaceApp("teams")
    }
    if arrange
        PlaceWindowInBounds hwnd, WorkspaceQuarterBounds(RightmostDisplay(DisplayWorkAreas()), "bottom")
    WinActivate hwnd
}
HelperMutexName(action) {
    if action = "workspace-start"
        return "Local\TriggerSearchWorkspace"
    if action = "close-apps"
        return "Local\TriggerSearchCloseApps"
    if action = "place-ready-amd"
        return "Local\TriggerSearchAMDPlacement"
    if action = "copilot" || action = "open-teams" || action = "join-zoom"
        return "Local\TriggerSearchApp-" action
    return "Local\TriggerSearchAdvancedMD"
}
TestWorkspaceAutomation() {
    global WorkspaceTestCalls
    WorkspaceTestCalls := []
    result := ExecuteWorkspaceSteps(31, WorkspaceFixtureStep)
    Assert WorkspaceTestCalls.Length = 5 && WorkspaceTestCalls[1] = "AdvancedMD"
        && WorkspaceTestCalls[5] = "Zoom" && result.Completed.Length = 4
        && result.Failed.Length = 1 && result.Failed[1] = "Copilot",
        "A failed stage must not prevent later applications from opening; Zoom runs last."
    WorkspaceTestCalls := []
    result := ExecuteWorkspaceSteps(1 | 8, WorkspaceFixtureStep)
    Assert WorkspaceTestCalls.Length = 2 && WorkspaceTestCalls[1] = "AdvancedMD"
        && WorkspaceTestCalls[2] = "Chrome" && result.Skipped.Length = 3,
        "Disabled application flags must be skipped without running their code."
    result := ExecuteWorkspaceSteps(0, WorkspaceFixtureStep)
    Assert result.Completed.Length = 0 && result.Failed.Length = 0 && result.Skipped.Length = 5,
        "A workspace with all applications disabled must launch nothing."
    area := {Left: 0, Top: 40, Right: 2561, Bottom: 1401}
    chrome := WorkspaceQuarterBounds(area, "top"), teams := WorkspaceQuarterBounds(area, "bottom")
    Assert chrome.X = 1280 && chrome.Width = 1281 && chrome.Y = 40
        && chrome.Height = 680 && teams.Y = 720 && teams.Height = 681,
        "Chrome and Teams must partition the right half, including taskbars and odd dimensions."
    style := 0x00CF0000
    Assert WorkspaceAppCandidate("copilot", "chrome.exe", "Microsoft 365 Copilot", style, 0)
        && WorkspaceAppCandidate("teams", "ms-teams.exe", "Chat | Microsoft Teams", style, 0),
        "Recognized main Copilot/Teams windows must be reusable."
    Assert !WorkspaceAppCandidate("copilot", "chrome.exe", "AdvancedMD - EHR", style, 0)
        && !WorkspaceAppCandidate("copilot", "notepad.exe", "Copilot", style, 0)
        && !WorkspaceAppCandidate("teams", "chrome.exe", "Microsoft Teams", style, 0)
        && !WorkspaceAppCandidate("teams", "ms-teams.exe", "Incoming call | Microsoft Teams", style, 0)
        && !WorkspaceAppCandidate("copilot", "chrome.exe", "Copilot is sharing your screen", style, 0),
        "Other apps, EHR windows, sharing notices and call windows must not be reused as workspace apps."
    Assert HelperMutexName("workspace-start") != HelperMutexName("launch-advancedmd")
        && HelperMutexName("launch-advancedmd") = HelperMutexName("mse"),
        "Workspace execution must be exclusive while preserving the clinical lock for AMD input."
    WorkspaceTestCalls := []
}
WorkspaceFixtureStep(step) {
    global WorkspaceTestCalls
    WorkspaceTestCalls.Push(step.Name)
    if step.Name = "Copilot"
        throw Error("Invented fixture failure")
}
Assert(condition, message) {
    if !condition
        throw Error(message)
}


; BEGIN SHARED CHROME FOCUS
; Only HWNDs, process IDs and usage order are remembered, never page titles.
ChromeFocusState() {
    static state := {Used: Map(), Excluded: Map(), Sequence: 0, Callback: 0, Hook: 0}
    return state
}

ChromeIsEhrTitle(title) {
    ; Exclude both AdvancedMD - EHR and AdvancedMD-EHR, plus AMD login pages.
    return InStr(StrLower(title), "advancedmd") != 0
}

ChromeHasMainFrame(style, owner, extendedStyle := 0) {
    return !owner && !(extendedStyle & 0x80)
        && (style & 0x00040000) && (style & 0x00080000)
}
ChromeIsBrowsingFrame(title, style, owner, extendedStyle := 0) {
    if ChromeIsEhrTitle(title) || Trim(title) = "" || RegExMatch(title, "i)\bCopilot\b")
        return false
    if RegExMatch(title, "i)^(?:Sign in(?: to your account)?|Microsoft account)(?:\s*[-|–—].*)?$")
        return false
    ; The screen-capture notice is its own Chrome_WidgetWin_1 window. Its
    ; "Hide" action minimizes it, so process/class checks alone can resurrect it.
    if RegExMatch(title, "i)(?:is sharing (?:your |the )?(?:screen|window|tab|audio)|sharing your screen|screen sharing|screen capture notification|ScreenCaptureNotificationUIViews)")
        return false
    ; Normal browsing windows are unowned, resizable frames with a system menu.
    ; Skip owned dialogs, WS_EX_TOOLWINDOW, and the non-resizable capture toolbar.
    return ChromeHasMainFrame(style, owner, extendedStyle)
}
ChromeIsBrowsingHwnd(hwnd) {
    try return WinGetProcessName(hwnd) = "chrome.exe"
        && ChromeIsBrowsingFrame(WinGetTitle(hwnd), WinGetStyle(hwnd),
            DllCall("GetWindow", "ptr", hwnd, "uint", 4, "ptr"), WinGetExStyle(hwnd))
    catch
        return false
}

StartChromeFocusTracking() {
    state := ChromeFocusState()
    if state.Hook
        return
    state.Callback := CallbackCreate(ChromeForegroundChanged, , 7)
    ; EVENT_SYSTEM_FOREGROUND, out-of-context, skipping this AHK process.
    state.Hook := DllCall("SetWinEventHook", "uint", 3, "uint", 3, "ptr", 0,
        "ptr", state.Callback, "uint", 0, "uint", 0, "uint", 2, "ptr")
    if !state.Hook {
        CallbackFree state.Callback
        state.Callback := 0
        return ; Normal desktop Z-order is the fallback if tracking is unavailable.
    }
    OnExit StopChromeFocusTracking
    ChromeForegroundChanged(0, 3, WinExist("A"), 0, 0, 0, 0)
}

StopChromeFocusTracking(*) {
    state := ChromeFocusState()
    if state.Hook
        DllCall("UnhookWinEvent", "ptr", state.Hook)
    if state.Callback
        CallbackFree state.Callback
    state.Hook := 0, state.Callback := 0
}

ChromeForegroundChanged(hook, event, hwnd, objectId, childId, threadId, eventTime) {
    try {
        if !hwnd || objectId || childId || WinGetProcessName(hwnd) != "chrome.exe"
            return
        state := ChromeFocusState()
        pid := WinGetPID(hwnd)
        if ChromeIsEhrTitle(WinGetTitle(hwnd)) || RegExMatch(WinGetTitle(hwnd), "i)\bCopilot\b")
            state.Excluded[hwnd] := pid
        state.Sequence += 1
        state.Used[hwnd] := {Pid: pid, Order: state.Sequence}
    }
}

GeneralChromeCandidates() {
    state := ChromeFocusState()
    candidates := []
    ; Windows enumerates in desktop Z-order. This seeds selection before any
    ; foreground history is observed; tracked use takes priority afterwards.
    for hwnd in WinGetList("ahk_exe chrome.exe ahk_class Chrome_WidgetWin_1") {
        try {
            title := WinGetTitle(hwnd)
            pid := WinGetPID(hwnd)
            if ChromeIsEhrTitle(title) || RegExMatch(title, "i)\bCopilot\b") {
                state.Excluded[hwnd] := pid
                continue
            }
            ; Keep known EHR/Copilot windows excluded if their active tab/title changes.
            if !ChromeIsBrowsingHwnd(hwnd)
                || (state.Excluded.Has(hwnd) && state.Excluded[hwnd] = pid)
                continue
            candidates.Push({Hwnd: hwnd, Pid: pid})
        }
    }
    return candidates
}

SelectGeneralChrome(candidates, used) {
    selected := 0, bestOrder := -1
    for window in candidates {
        order := used.Has(window.Hwnd) && used[window.Hwnd].Pid = window.Pid
            ? used[window.Hwnd].Order : 0
        if order > bestOrder
            selected := window.Hwnd, bestOrder := order
    }
    return selected
}

ActivateGeneralChrome(hwnd) {
    ; Recheck the live title immediately before activating this exact HWND.
    if !WinExist(hwnd) || !ChromeIsBrowsingHwnd(hwnd)
        return false
    WinActivate hwnd ; Automatically restores a minimized window; keeps normal placement.
    return !!WinWaitActive(hwnd, , 2)
}

FocusGeneralChrome(quiet := false, *) {
    static busy := false
    if busy
        return 0
    busy := true
    try {
        state := ChromeFocusState()
        hwnd := SelectGeneralChrome(GeneralChromeCandidates(), state.Used)
        if hwnd && ActivateGeneralChrome(hwnd)
            return hwnd
        ; A separate blank window prevents Chrome from reusing the EHR window
        ; when it is the only Chrome window. No clinical URL or data is supplied.
        Run 'chrome.exe --new-window "about:blank"'
        deadline := A_TickCount + 7000
        while A_TickCount < deadline {
            Sleep 100
            hwnd := SelectGeneralChrome(GeneralChromeCandidates(), state.Used)
            if hwnd && ActivateGeneralChrome(hwnd)
                return hwnd
        }
        if !quiet
            TrayTip "Chrome was started, but its browsing window could not be focused yet.", "Trigger Search"
    } catch {
        if !quiet
            TrayTip "Could not focus or open Chrome. Check that Google Chrome is installed.", "Trigger Search"
    } finally {
        busy := false
    }
    return 0
}

TestGeneralChromeSelection() {
    for title in ["AdvancedMD - EHR - Google Chrome", "AdvancedMD-EHR", "advancedmd – ehr",
        "Login | AdvancedMD", "AdvancedMD — EHR"]
        Assert ChromeIsEhrTitle(title), "All known AdvancedMD title variants must be excluded from general Chrome."
    Assert !ChromeIsEhrTitle("General browsing - Google Chrome"), "General browsing titles must remain eligible."
    frameStyle := 0x00CF0000
    Assert ChromeIsBrowsingFrame("General browsing - Google Chrome", frameStyle, 0),
        "Normal resizable browsing frames must be eligible."
    for notice in ["Clinician Blueprint AI is sharing your screen and audio",
        "example.test is sharing your screen.", "Screen sharing", "ScreenCaptureNotificationUIViews"]
        Assert !ChromeIsBrowsingFrame(notice, frameStyle, 0),
            "Sharing notices must never be candidates even if they have ordinary window styles."
    Assert !ChromeIsBrowsingFrame("Sign in to your account - Google Chrome", frameStyle, 0),
        "A Microsoft sign-in prompt must not become the general browsing workspace window."
    Assert !ChromeIsBrowsingFrame("Microsoft 365 Copilot", frameStyle, 0),
        "The dedicated Copilot window must never become general browsing Chrome."
    Assert !ChromeIsBrowsingFrame("Google Chrome", 0x80000000, 0)
        && !ChromeIsBrowsingFrame("General browsing", frameStyle, 10)
        && !ChromeIsBrowsingFrame("General browsing", frameStyle, 0, 0x80),
        "Popup frames, owned dialogs and tool windows must never steal Alt+X."
    windows := [{Hwnd: 100, Pid: 1}, {Hwnd: 200, Pid: 2}]
    Assert SelectGeneralChrome(windows, Map()) = 100,
        "Initial selection must follow desktop Z-order when no usage history exists."
    usage := Map(100, {Pid: 1, Order: 10}, 200, {Pid: 2, Order: 20})
    Assert SelectGeneralChrome(windows, usage) = 200,
        "Observed most-recent usage must override desktop Z-order."
    usage[200].Pid := 99
    Assert SelectGeneralChrome(windows, usage) = 100,
        "Reused window handles must not inherit a different process's usage history."
    Assert SelectGeneralChrome([], usage) = 0, "No eligible window must request a new Chrome window."
}
; END SHARED CHROME FOCUS

; Close application windows gracefully. No taskkill, app-process termination,
; automatic save/discard choice, session logoff or Windows shutdown is used.
CloseApplicationCandidate(process, className, title, style, extendedStyle, owner, zoomMain := false) {
    process := StrLower(process)
    if RegExMatch(process, "i)^autohotkey.*\.exe$")
        || process = "trigger-search.exe" || process = "triggersearch.exe"
        return false
    if className = "Progman" || className = "WorkerW" || className = "Shell_TrayWnd"
        || className = "Shell_SecondaryTrayWnd" || className = "#32770"
        return false
    shell := Map("shellexperiencehost.exe", true, "startmenuexperiencehost.exe", true,
        "searchhost.exe", true, "textinputhost.exe", true, "lockapp.exe", true,
        "dwm.exe", true, "winlogon.exe", true)
    if shell.Has(process)
        return false
    if process = "explorer.exe" && className != "CabinetWClass" && className != "ExploreWClass"
        return false
    ; A known hidden main Zoom meeting can exist while its mini view is visible.
    if zoomMain && process = "zoom.exe"
        return true
    if owner || (extendedStyle & 0x80) || Trim(title) = ""
        return false
    return !!(style & 0x00080000)
        && (((style & 0x00C00000) = 0x00C00000) || (style & 0x00040000))
}
CloseApplicationEntry(hwnd, zoomMain := false) {
    try {
        process := WinGetProcessName(hwnd)
        className := WinGetClass(hwnd)
        title := WinGetTitle(hwnd)
        verifiedZoom := zoomMain && process = "Zoom.exe" && ZoomMeetingCandidate(title, className)
        if CloseApplicationCandidate(process, className, title, WinGetStyle(hwnd),
            WinGetExStyle(hwnd), DllCall("GetWindow", "ptr", hwnd, "uint", 4, "ptr"), verifiedZoom)
            return {Hwnd: hwnd, Pid: WinGetPID(hwnd), ZoomMain: verifiedZoom}
    }
    return 0
}
CaptureCloseApplications() {
    entries := [], seen := Map()
    for hwnd in WinGetList() {
        if entry := CloseApplicationEntry(hwnd) {
            entries.Push(entry)
            seen[hwnd] := true
        }
    }
    previous := DetectHiddenWindows(true)
    try {
        for hwnd in WinGetList("ahk_exe Zoom.exe") {
            if !seen.Has(hwnd) && (entry := CloseApplicationEntry(hwnd, true)) && entry.ZoomMain {
                entries.Push(entry)
                seen[hwnd] := true
            }
        }
    } finally {
        DetectHiddenWindows previous
    }
    return entries
}
RequestApplicationClose(entry) {
    ; Verify the same PID and current eligibility immediately before posting.
    if !WinExist(entry.Hwnd) || WinGetPID(entry.Hwnd) != entry.Pid
        return 0
    if !CloseApplicationEntry(entry.Hwnd, entry.ZoomMain)
        return 0
    return DllCall("PostMessageW", "ptr", entry.Hwnd, "uint", 0x0010,
        "ptr", 0, "ptr", 0, "int") ? 1 : -1
}
DispatchApplicationCloses(entries, sender := 0) {
    result := {Requested: 0, Skipped: 0, Failed: 0}
    ; A single initial snapshot: never enumerate or act on new Save/Discard or
    ; End Meeting dialogs that appear in response to these close requests.
    for entry in entries {
        try {
            status := sender ? sender.Call(entry) : RequestApplicationClose(entry)
            if status > 0
                result.Requested += 1
            else if status = 0
                result.Skipped += 1
            else
                result.Failed += 1
        } catch {
            result.Failed += 1
        }
    }
    return result
}
CloseApplications() {
    global DryRun, Steps
    if DryRun {
        Steps.Push(["Close applications", "normal WM_CLOSE requests only"])
        return
    }
    result := DispatchApplicationCloses(CaptureCloseApplications())
    message := "Close requests sent to " result.Requested " application windows."
    message .= " Finish any save or meeting prompts."
    if result.Failed
        message .= " Some windows could not be asked to close."
    TrayTip message, "Trigger Search"
}
TestCloseApplicationPolicy() {
    style := 0x00CF0000
    Assert CloseApplicationCandidate("chrome.exe", "Chrome_WidgetWin_1", "Browser", style, 0, 0)
        && CloseApplicationCandidate("explorer.exe", "CabinetWClass", "Folder", style, 0, 0),
        "Normal application and File Explorer windows must receive close requests."
    for process in ["AutoHotkey64.exe", "AutoHotkey.exe", "TriggerSearch.exe", "dwm.exe", "StartMenuExperienceHost.exe"]
        Assert !CloseApplicationCandidate(process, "AppWindow", "Application", style, 0, 0),
            "AHK launchers, keyboard listeners and Windows shell processes must be protected."
    Assert !CloseApplicationCandidate("explorer.exe", "Shell_TrayWnd", "Taskbar", style, 0, 0)
        && !CloseApplicationCandidate("explorer.exe", "WorkerW", "Desktop", style, 0, 0)
        && !CloseApplicationCandidate("notepad.exe", "#32770", "Save changes", style, 0, 0)
        && !CloseApplicationCandidate("chrome.exe", "Chrome_WidgetWin_1", "Dialog", style, 0, 123)
        && !CloseApplicationCandidate("chrome.exe", "Chrome_WidgetWin_1", "Toolbar", style, 0x80, 0),
        "Shells, save prompts, owned dialogs and tool windows must never be close targets."
    Assert CloseApplicationCandidate("Zoom.exe", "ZPContentViewWndClass", "", 0, 0, 0, true)
        && !CloseApplicationCandidate("notepad.exe", "ZPContentViewWndClass", "", 0, 0, 0, true),
        "Only an identified Zoom main window may bypass ordinary visibility/frame checks."
    captured := [{Hwnd: 1}, {Hwnd: 2}]
    sent := []
    result := DispatchApplicationCloses(captured, (entry) => ClosePolicyFixtureSend(entry, sent))
    Assert result.Requested = 1 && result.Skipped = 1 && sent.Length = 2,
        "The dispatcher must use the supplied snapshot and count requests without force-killing apps."
}
ClosePolicyFixtureSend(entry, sent) {
    sent.Push(entry.Hwnd)
    return entry.Hwnd = 1 ? 1 : 0
}
TestCloseApplicationsUI() {
    ; Only explicitly created test HWNDs are sent a close request. Never call the
    ; production capture-all function from automated tests on a real workstation.
    fixture := Gui("+Resize", "Close request fixture")
    state := {Requests: 0, Prompt: 0}
    fixture.OnEvent("Close", (*) => ClosePromptFixture(fixture, state))
    try {
        fixture.Show("NA w300 h150")
        result := DispatchApplicationCloses([{Hwnd: fixture.Hwnd}],
            (entry) => DllCall("PostMessageW", "ptr", entry.Hwnd, "uint", 0x0010, "ptr", 0, "ptr", 0, "int"))
        deadline := A_TickCount + 1500
        while !state.Requests && A_TickCount < deadline
            Sleep 30
        Assert result.Requested = 1 && state.Requests = 1 && WinExist(fixture.Hwnd)
            && IsObject(state.Prompt) && WinExist(state.Prompt.Hwnd),
            "Graceful close must leave an application's save prompt available, without killing it or choosing a button."
    } finally {
        if IsObject(state.Prompt)
            state.Prompt.Destroy()
        fixture.Destroy()
    }
}
ClosePromptFixture(owner, state) {
    state.Requests += 1
    state.Prompt := Gui("+Owner" owner.Hwnd, "Save fixture")
    state.Prompt.AddText(, "Invented unsaved document: waiting for the user.")
    state.Prompt.Show("NA w340 h100")
    return true ; Model an app refusing to close until the user chooses.
}
