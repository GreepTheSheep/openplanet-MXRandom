namespace PluginSettings {
    [Setting hidden]
    bool HideWithGameUI = true;

    [Setting hidden]
    bool HideWithOP = false;

    [Setting hidden]
    bool CloseOverlayOnMapLoad = true;

    [Setting hidden]
    bool RMC_DisplayCurrentMap = true;

    [Setting hidden]
    bool RMC_ConfirmReset = false;

    [Setting hidden]
    bool RMC_AutoSwitch = true;

    [Setting hidden]
    bool RMC_ExitMapOnEndTime = false;

    [Setting hidden]
    bool RMC_AlwaysShowBtns = true;

    [Setting hidden]
    bool RMC_DisplayPace = false;

    [Setting hidden]
    uint RMC_TagsLength = 1;

    [Setting hidden]
    bool RMC_ShowAwards = false;

    [Setting hidden]
    bool RMC_SurvivalShowSurvivedTime = true;

    [Setting hidden]
    bool RMC_DisplayMapTimeSpent = true;

    [Setting hidden]
    bool RMC_DisplayMapDate = true;

    [Setting hidden]
#if TMNEXT
    bool RMC_PrepatchTagsWarns = true;
#else
    bool RMC_PrepatchTagsWarns = false;
#endif

    [Setting hidden]
    bool RMC_EditedMedalsWarns = true;

    [Setting hidden]
    bool RMC_DisplayGoalTimes = false;

    [Setting hidden]
    int RMC_ImageSize = 25;

    [Setting hidden]
    bool RMC_ObjectiveMode_DisplayRemaininng = true;

    [Setting hidden]
    int RMC_Together_ClubId = 0;

    [Setting hidden]
    int RMC_Together_RoomId = 0;

    [Setting hidden]
    bool RMC_RUN_AUTOSAVE = true;

#if MP4
    [Setting hidden]
    bool RMC_PauseWhenMenuOpen = true;
#endif

    [Setting hidden]
    bool RMC_SkipPrepatch = false;

#if TMNEXT
    [Setting hidden]
    bool RMC_PushLeaderboardResults = true;
#else
    bool RMC_PushLeaderboardResults = false;
#endif

    [Setting hidden]
    bool RMC_ShowFullPickInfo = true;
    
    [Setting hidden]
    bool RMC_DefaultFullInfo = false;
    
    [Setting hidden]
    bool RMC_IncludeRecordInfo = true;

    [Setting hidden]
    int RMC_PollDuration = 15;

    [Setting hidden]
    bool RMC_TwitchSubsOnly = false;

    [Setting hidden]
    bool RMC_FastRandomizer = false;
    
    [Setting hidden]
    bool RMC_StartPollAutomatically = false;
    
    [Setting hidden]
    uint RMC_PollStartWaitingTime = 5;
    
    [Setting hidden]
    bool RMC_TwitchSendMessages = false;

    [Setting hidden]
    Y_Alignment RMC_Y_Alignment = Y_Alignment::None;

    [Setting hidden]
    X_Alignment RMC_X_Alignment = X_Alignment::None;
    
    [Setting hidden]
    int RMC_WindowMargin = 0;

    [Setting hidden]
    bool RMC_PadNavigationPicks = false;

    [SettingsTab name="Random Map Challenge" order="1" icon="Random"]
    void RenderRMCSettingTab() {
        UI::BeginTabBar("RMCSettingsCategoryTabBar", UI::TabBarFlags::FittingPolicyResizeDown);

        if (UI::BeginTabItem(Icons::Cogs + " General")) {
            if (UI::OrangeButton("Reset to default")) {
                RMC_AutoSwitch = true;
                RMC_ExitMapOnEndTime = false;
                RMC_RUN_AUTOSAVE = true;
#if MP4
                RMC_PauseWhenMenuOpen = true;
#endif
                RMC_ConfirmReset = false;
#if TMNEXT
                RMC_SkipPrepatch = false;
                RMC_PushLeaderboardResults = true;
#endif
                RMC_PollDuration = 15;
                RMC_TwitchSubsOnly = false;
                RMC_FastRandomizer = false;
                RMC_StartPollAutomatically = false;
                RMC_PollStartWaitingTime = 5;
                RMC_PadNavigationPicks = false;
                RMC_ShowFullPickInfo = true;
                RMC_DefaultFullInfo = false;
                RMC_IncludeRecordInfo = true;
                RMC_TwitchSendMessages = false;
            }

            RMC_AutoSwitch = UI::Checkbox("Automatically switch map after getting the " + tostring(GoalMedal) + " medal", RMC_AutoSwitch);
            RMC_ExitMapOnEndTime = UI::Checkbox("Exit the map when the timer is up", RMC_ExitMapOnEndTime);
            RMC_RUN_AUTOSAVE = UI::Checkbox("Automatically save the current run after stopping it", RMC_RUN_AUTOSAVE);
#if MP4
            RMC_PauseWhenMenuOpen = UI::Checkbox("Pause timer when the pause menu is open", RMC_PauseWhenMenuOpen);
#endif
            RMC_ConfirmReset = UI::Checkbox("Display confirm dialog when resetting the current run", RMC_ConfirmReset);

#if TMNEXT
            RMC_SkipPrepatch = UI::Checkbox("Automatically skip prepatch maps", RMC_SkipPrepatch);

            RMC_PushLeaderboardResults = UI::Checkbox("Upload every RMC/RMS run to the leaderboard", RMC_PushLeaderboardResults);
            UI::SettingDescription("The leaderboard is available on https://flinkblog.de/RMC/");
#endif

            UI::PaddedHeaderSeparator("Map picks");
            
            RMC_ShowFullPickInfo = UI::Checkbox("Show extra map pick information on hover", RMC_ShowFullPickInfo);
            UI::SettingDescription("If enabled, hovering a map pick will display extra information, like upload date, tags, author time, and more.");

            UI::BeginDisabled(!RMC_ShowFullPickInfo);

            RMC_DefaultFullInfo = UI::Checkbox("Display extra map pick information by default", RMC_DefaultFullInfo);
            UI::SettingDescription("If enabled, the extra map pick information is displayed without requiring to hover the map.\n\nHovering the pick will hide the information.");

#if TMNEXT
            RMC_IncludeRecordInfo = UI::Checkbox("Include AT, WR, and player count information", RMC_IncludeRecordInfo);
            UI::SettingDescription("If enabled, the extra information will include the Author medal time, player count, and current World Record\n\nDisable for a more blind experience");
#else
            RMC_IncludeRecordInfo = UI::Checkbox("Include Author medal information", RMC_IncludeRecordInfo);
            UI::SettingDescription("If enabled, the extra information will include the Author medal time\n\nDisable for a more blind experience");
#endif

            UI::EndDisabled();

            RMC_PadNavigationPicks = UI::Checkbox("Enable pad navigation for map picks", RMC_PadNavigationPicks);
            UI::SettingDescription("If enabled, map picks can be selected using a pad.\n\nNote: Inputs will still be sent to the game in the background.");

            UI::PaddedHeaderSeparator("Polls");

            UI::SetNextItemWidth(300);
            RMC_PollDuration = UI::SliderInt("Poll duration (seconds)", RMC_PollDuration, 10, 120);

            RMC_TwitchSubsOnly = UI::Checkbox("Subscriber-only mode", RMC_TwitchSubsOnly);
            UI::SettingDescription("If enabled, only subscribers can vote in Twitch polls to pick maps");

            RMC_FastRandomizer = UI::Checkbox("Fast poll tiebreaker", RMC_FastRandomizer);
            UI::SettingDescription("If enabled, the plugin will skip the animation when picking a random map from a tied poll");
            
            RMC_StartPollAutomatically = UI::Checkbox("Start polls automatically", RMC_StartPollAutomatically);
            UI::SettingDescription("If enabled, polls will be started automatically.\n\nConfigure the waiting time with the \"Start waiting time\" setting.");

            UI::SetNextItemWidth(300);
            RMC_PollStartWaitingTime = UI::SliderUint("Start waiting time (seconds)", RMC_PollStartWaitingTime, 0, 30, "%d", UI::SliderFlags::AlwaysClamp);
            UI::SettingDescription("How many seconds the plugin should wait before starting the poll automatically.\n\nSet to 0 to start them instantly.");

#if DEPENDENCY_TWITCHBASE
            RMC_TwitchSendMessages = UI::Checkbox("Send poll updates to Twitch chat", RMC_TwitchSendMessages);
            UI::SettingDescription("If enabled, the plugin will send messages to the chat when the Twitch poll starts and ends. Only useful with the \"Twitch votes\" run setting.\n\nNote: Messages will be sent to the account logged in to Twitch Base.");
#else
            UI::BeginDisabled();
            UI::Checkbox("Send poll updates to Twitch chat", false);
            UI::EndDisabled();

            UI::SettingDescription("If enabled, the plugin will send messages to the chat when the Twitch poll starts and ends. Only useful with the \"Twitch votes\" run setting.\n\nInstall Twitch Base to use this setting.");
#endif

            UI::EndTabItem();
        }

        if (UI::BeginTabItem(Icons::WindowMaximize + " Display")) {
            if (UI::OrangeButton("Reset to default")) {
                HideWithGameUI = true;
                HideWithOP = false;
                CloseOverlayOnMapLoad = true;
                RMC_AlwaysShowBtns = true;
                RMC_DisplayGoalTimes = false;
                RMC_DisplayMapTimeSpent = true;
                RMC_DisplayPace = false;
                RMC_SurvivalShowSurvivedTime = true;
                RMC_ImageSize = 25;
                RMC_DisplayCurrentMap = true;
                RMC_ShowAwards = false;
                RMC_DisplayMapDate = true;
#if TMNEXT
                RMC_PrepatchTagsWarns = true;
#endif
                RMC_EditedMedalsWarns = true;
                RMC_TagsLength = 1;
                RMC_Y_Alignment = Y_Alignment::None;
                RMC_X_Alignment = X_Alignment::None;
                RMC_WindowMargin = 0;
            }

            HideWithGameUI = UI::Checkbox("Show/Hide with game UI", HideWithGameUI);
            HideWithOP = UI::Checkbox("Show/Hide with Openplanet overlay", HideWithOP);
            CloseOverlayOnMapLoad = UI::Checkbox("Hide Openplanet overlay on map loading", CloseOverlayOnMapLoad);

            UI::SetItemText("Window Alignment:", 225);
            if (UI::BeginCombo("##YAlignment", tostring(RMC_Y_Alignment))) {
                for (int i = 0; i < Y_Alignment::Last; i++) {
                    if (UI::Selectable(tostring(Y_Alignment(i)), RMC_Y_Alignment == Y_Alignment(i))) {
                        RMC_Y_Alignment = Y_Alignment(i);
                    }
                }

                UI::EndCombo();
            }

            UI::SameLine();

            UI::SetNextItemWidth(100);
            if (UI::BeginCombo("##XAlignment", tostring(RMC_X_Alignment))) {
                for (int i = 0; i < X_Alignment::Last; i++) {
                    if (UI::Selectable(tostring(X_Alignment(i)), RMC_X_Alignment == X_Alignment(i))) {
                        RMC_X_Alignment = X_Alignment(i);
                    }
                }

                UI::EndCombo();
            }

            UI::SetNextItemWidth(300);
            RMC_WindowMargin = UI::SliderInt("Window margin", RMC_WindowMargin, 0, 150, "%dpx", UI::SliderFlags::AlwaysClamp);
            UI::SettingDescription("The margin there should be between the window and the screen borders, when using a window alignment.");

            UI::PaddedHeaderSeparator("Game modes");

            RMC_AlwaysShowBtns = UI::Checkbox("Show buttons when the Openplanet overlay is hidden", RMC_AlwaysShowBtns);
            RMC_DisplayGoalTimes = UI::Checkbox("Display goal times", RMC_DisplayGoalTimes);
            RMC_DisplayMapTimeSpent = UI::Checkbox("Time spent on the map", RMC_DisplayMapTimeSpent);
            RMC_DisplayPace = UI::Checkbox("Show the pace of the current run", RMC_DisplayPace);
            RMC_SurvivalShowSurvivedTime = UI::Checkbox("Total time survived (Survival only)", RMC_SurvivalShowSurvivedTime);
            UI::SetNextItemWidth(300);
            RMC_ImageSize = UI::SliderInt("Medals size", RMC_ImageSize, 15, 35);

            UI::PaddedHeaderSeparator("Map");

            RMC_DisplayCurrentMap = UI::Checkbox("Display the current map information", RMC_DisplayCurrentMap);

            UI::BeginDisabled(!RMC_DisplayCurrentMap);

            RMC_ShowAwards = UI::Checkbox("Award count", RMC_ShowAwards);
            RMC_DisplayMapDate = UI::Checkbox("Upload date", RMC_DisplayMapDate);

#if TMNEXT
            RMC_PrepatchTagsWarns = UI::Checkbox("Prepatch warnings", RMC_PrepatchTagsWarns);
            UI::SettingDescription("Display a warning if the map was built before certain physics patches (e.g. the bobsleigh update)");
#endif
            RMC_EditedMedalsWarns = UI::Checkbox("Edited medals warnings", RMC_EditedMedalsWarns);
            UI::SettingDescription("Display a warning if the map has medal times that differ from the default formula.");

            UI::SetNextItemWidth(200);
            RMC_TagsLength = UI::SliderInt("Tags displayed (0: hidden)", RMC_TagsLength, 0, 5);

            UI::EndDisabled();

            UI::EndTabItem();
        }

        UI::EndTabBar();
    }
}