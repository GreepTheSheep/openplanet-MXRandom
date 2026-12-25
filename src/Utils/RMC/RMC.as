class RMC {
    // Settings
    RunSettings@ RunConfig = RunSettings(this.Mode);

    // Medals
    int GoalMedalCount = 0;
    bool GotGoalMedal = false;
    int BelowMedalCount = 0;
    bool GotBelowMedal = false;
    int FreeSkipsUsed = 0;

    // Status
    bool IsInited = false;
    bool IsPaused = false;
    bool IsRunning = false;
    bool IsStarting = false;
    bool IsSwitchingMap = false;
    bool IsPreloading = false;

    // Map
    MX::MapInfo@ currentMap;
    MX::MapInfo@ nextMap;
    array<MX::MapInfo@> playedMaps;
    array<MX::MapInfo@> mapPicks;
    int TimeSpentMap = -1;
    int PBOnMap = -1; // for autosaves on PBs
    bool IsMapInvalidated = false;

    // Timer
    int _TimeLeft = TimeLimit;
    int _TotalTime = 0;

    bool ContinueSavedRun = false;
    bool CancelledRun = false;
    bool UnpauseOnExit = false;
    bool UserEndedRun = false; // Check if the user has clicked on "Stop..." button
    
    int VetoesUsed = 0;

    string get_ModeName() {
        return "Random Map Challenge";
    }

    RMC::GameMode get_Mode() {
        return RMC::GameMode::Challenge;
    }

    void LoadSave(Json::Value@ save) {
        if (save.HasKey("Settings")) {
            @RunConfig = RunSettings(save["Settings"]);
        }

        GoalMedalCount = save["PrimaryCounterValue"];
        BelowMedalCount = save["SecondaryCounterValue"];
        GotGoalMedal = save["GotGoalMedal"];
        PBOnMap = save["PBOnMap"];
        TimeSpentMap = save["TimeSpentOnMap"];
        GotBelowMedal = save["GotBelowMedal"];
        FreeSkipsUsed = save["FreeSkipsUsed"];
        TimeLeft = save["TimeLeft"];
        TotalTime = save["TotalTime"];
        
        IsMapInvalidated = save.Get("IsMapInvalidated", false);
        VetoesUsed = save.Get("VetoesUsed", 0);

        if (save.HasKey("PlayedMaps")) {
            Json::Value@ saveMaps = save["PlayedMaps"];

            for (uint i = 0; i < saveMaps.Length; i++) {
                try {
                    Json::Value@ map = saveMaps[i];
                    playedMaps.InsertLast(MX::MapInfo(map));
                } catch {
                    Log::Error("[LoadSave] Error converting map in save file:" + getExceptionInfo());
                }
            }
        }
    }

    void CheckSave() {
        Json::Value@ save = DataManager::GetRunSave();

        if (save is null) {
            return;
        }

        auto saveDialog = ContinueSavedRunModalDialog(this, save);
        Renderables::Add(saveDialog);

        while (!saveDialog.HasCompletedCheckbox) {
            if (saveDialog.ShouldDisappear()) {
                CancelledRun = true;
                return;
            }

            sleep(100);
        }

        if (!ContinueSavedRun) {
            return;
        }

        LoadSave(save);

        MX::MapInfo@ map = MX::MapInfo(save["MapData"]);
        map.PlayedAt = Time::Stamp;
        Log::LoadingMapNotification(map);
        DataManager::SaveMapToRecentlyPlayed(map);
        await(startnew(TM::LoadMap, map));
    }

    void Start() {
        RMC::ShowTimer = true;
        IsStarting = true;

        CheckSave();

        if (CancelledRun) {
            IsStarting = false;
            RMC::ShowTimer = false;

            return;
        }

        if (!ContinueSavedRun) {
            if (RunConfig.MapPicks) {
                while (!UserEndedRun) {
                    MX::MapInfo@ map = MX::GetRandomMap(RunConfig.CustomSearchFilters);

                    if (map !is null && mapPicks.Find(map) == -1) {
                        map.PrecacheThumbnail();
                        mapPicks.InsertLast(map);

                        if (mapPicks.Length == 3) {
                            break;
                        }
                    }

                    sleep(1000);
                }

                MX::MapInfo@ pickedMap = PickMap();

                if (UserEndedRun || (!IsRunning && !IsStarting) || pickedMap is null) {
                    return;
                }

                Log::LoadingMapNotification(pickedMap);
                DataManager::SaveMapToRecentlyPlayed(pickedMap);
                await(startnew(TM::LoadMap, pickedMap));
            } else {
                MX::LoadRandomMap(RunConfig.CustomSearchFilters);
            }
        }

        @currentMap = MX::MapInfo(DataJson["recentlyPlayed"][0]);

        while (!TM::IsMapLoaded() || !TM::IsPlayerReady()) {
            yield();
        }

        playedMaps.InsertLast(currentMap);
        currentMap.TrackStats();
        StartTimer();

        UI::ShowNotification("\\$080" + ModeName + " started!", "Good Luck!");
        IsInited = true;

        // Clear the currently saved data so you cannot load into the same state multiple times
        DataManager::RemoveCurrentSaveFile();
        IsStarting = false;
    }

    void Reset() {
        if (PluginSettings::RMC_ConfirmReset) {
            bool needUnpause = !IsPaused;
            IsPaused = true;

            auto resetDialog = ResetRunModalDialog(this);
            Renderables::Add(resetDialog);

            while (!resetDialog.HasCompletedCheckbox) {
                sleep(100);
            }

            if (!resetDialog.ResetRun) {
                if (needUnpause) {
                    IsPaused = false;
                }

                return;
            }
        }

        GoalMedalCount = 0;
        BelowMedalCount = 0;
        TimeLeft = TimeLimit;
        TotalTime = 0;
        FreeSkipsUsed = 0;
        VetoesUsed = 0;
        playedMaps.RemoveRange(0, playedMaps.Length);

        DataManager::RemoveCurrentSaveFile();

        Log::Info("Resetting " + ModeName + "...",  true);
        startnew(CoroutineFunc(SwitchMap));
    }

    void UpdateSettings(RunSettings@ newSettings) {
        bool updatePreload = ShouldUpdateMap(RunConfig, newSettings);

        if (RunConfig.Category == RMC::Category::Custom || this.Mode == RMC::GameMode::Objective) {
            int oldLimit = TimeLimit;
            @RunConfig = newSettings;
            TimeLeft += (TimeLimit - oldLimit);

            if (!RunConfig.InvalidateGhosts && IsMapInvalidated) {
                IsMapInvalidated = false;
            }

            if (IsPaused && !IsMapInvalidated && !UnpauseOnExit) {
                IsPaused = false;
            }
        }
        
        while (IsPreloading) {
            yield();
        }
        
        if (updatePreload) {
            PreloadNextMap();
        }
    }
    
    bool ShouldUpdateMap(RunSettings@ old, RunSettings@ new) {
        if (new.Category != RMC::Category::Custom) {
            return false;
        }
        
        return old.CustomSearchFilters != new.CustomSearchFilters
            || old.SkipDuplicateMaps != new. SkipDuplicateMaps
            || old.SkipUnbeatenMedals != new.SkipUnbeatenMedals
            || old.SkipUnbeatenMaps != new.SkipUnbeatenMaps
            || old.FilterLowEffort != new.FilterLowEffort
            || old.FilterUntagged != new.FilterUntagged
            || old.MapPicks != new.MapPicks;
    }

    Json::Value@ ToJson() {
        Json::Value@ json = Json::Object();

        json["PrimaryCounterValue"] = GoalMedalCount;
        json["SecondaryCounterValue"] = BelowMedalCount;
        json["FreeSkipsUsed"] = FreeSkipsUsed;
        json["GotGoalMedal"] = GotGoalMedal;
        json["GotBelowMedal"] = GotBelowMedal;
        json["MapData"] = currentMap.ToJson();
        json["TotalTime"] = TotalTime;
        json["TimeLeft"] = TimeLeft;
        json["TimeSpentOnMap"] = TimeSpentMap;
        json["PBOnMap"] = PBOnMap;
        json["Settings"] = RunConfig.ToJson();
        json["IsMapInvalidated"] = IsMapInvalidated;
        json["GameMode"] = this.Mode;
        json["VetoesUsed"] = VetoesUsed;

        Json::Value mapsArray = Json::Array();
        for (uint i = 0; i < playedMaps.Length; i++) {
            mapsArray.Add(playedMaps[i].ToJson());
        }

        json["PlayedMaps"] = mapsArray;

        return json;
    }

    int get_TimeLimit() { return RunConfig.MaxTimer * 60 * 1000; }

    int get_TimeLeft() {
        return Math::Max(0, Math::Min(TimeLimit, _TimeLeft));
    }

    void set_TimeLeft(int n) {
        _TimeLeft = Math::Clamp(n, 0, TimeLimit);
    }

    int get_TotalTime() {
        return _TotalTime;
    }

    void set_TotalTime(int n) {
        _TotalTime = Math::Max(0, n);
    }

    bool InCurrentMap() {
        return currentMap !is null && TM::IsMapCorrect(currentMap.MapUid);
    }

    void ReturnToMap() {
        UI::ShowNotification("Returning to current map...");
        await(startnew(TM::LoadMap, currentMap));

        Log::Trace("[ReturnToMap] Waiting to be back to the current map.");

        while (!TM::IsMapLoaded()) {
            sleep(100);
        }

        Log::Trace("[ReturnToMap] Back to current map!");
        
        if (GotGoalMedal || IsMapInvalidated) {
            return;
        }

        Log::Trace("[ReturnToMap] Waiting for player to be ready.");

        while (!TM::IsPlayerReady()) {
            yield();
        }

        Log::Trace("[ReturnToMap] Player is ready, unpausing timer.");

        IsPaused = false;
    }

    void HighlightCurrentMap() {
        if ((!IsRunning && !IsStarting) || IsSwitchingMap) {
            return;
        }

        if (currentMap is null) {
            return;
        }

        currentMap.Highlighted = !currentMap.Highlighted;
        UI::ShowNotification((currentMap.Highlighted ? "Highlighted" : "Unhighlighted") + " " + currentMap.Name);
    }

    bool get_ModeHasBelowMedal() {
        return RunConfig.GoalMedal != Medals::Bronze;
    }

    bool AreGoalMedalsEdited() {
        if (currentMap.IsMedalEdited(RunConfig.GoalMedal)) {
            return true;
        }

        if (ModeHasBelowMedal) {
            Medals belowMedal = Medals(RunConfig.GoalMedal - 1);
            return currentMap.IsMedalEdited(belowMedal);
        }

        return false;
    }

    void RenderGoalTimes() {
        if (!InCurrentMap()) {
            return;
        }

        UI::Text(UI::GetMedalIcon(RunConfig.GoalMedal) + " Goal: " + UI::FormatTime(GoalTime, currentMap.Type));

        if (RunConfig.CalculateMedals && currentMap.IsMedalEdited(RunConfig.GoalMedal)) {
            UI::SameLine();
            UI::Text(Icons::Pencil);
            UI::SetItemTooltip("The author has edited the " + tostring(RunConfig.GoalMedal) + " medal to make it harder.\n\nThe plugin will use this time instead.");
        }

        if (!ModeHasBelowMedal) {
            return;
        }

        Medals belowMedal = Medals(RunConfig.GoalMedal - 1);
        UI::Text(UI::GetMedalIcon(belowMedal) + " Below goal: " + UI::FormatTime(BelowGoalTime, currentMap.Type));

        if (RunConfig.CalculateMedals && currentMap.IsMedalEdited(belowMedal)) {
            UI::SameLine();
            UI::Text(Icons::Pencil);
            UI::SetItemTooltip("The author has edited the " + tostring(belowMedal) + " medal to make it harder.\n\nThe plugin will use this time instead.");
        }
    }

    bool get_RenderButtons() {
        return PluginSettings::RMC_AlwaysShowBtns || UI::IsOverlayShown();
    }

    void Render() {
        string lastLetter = tostring(this.Mode).SubStr(0,1);
        if (IsRunning && RenderButtons) {
            if (UI::RedButton(Icons::Times + " Stop RM" + lastLetter)) {
                UserEndedRun = true;
                IsRunning = false;
                RMC::ShowTimer = false;

                if (this.Mode == RMC::GameMode::Challenge || this.Mode == RMC::GameMode::Survival) {
                    if (GoalMedalCount != 0 || BelowMedalCount != 0 || GotBelowMedal || GotGoalMedal) {
                        if (!PluginSettings::RMC_RUN_AUTOSAVE) {
                            Renderables::Add(SaveRunQuestionModalDialog(this));
                        } else {
                            DataManager::SaveCurrentRunData();
                            vec4 color = UI::HSV(0.25, 1, 0.7);
                            UI::ShowNotification(PLUGIN_NAME, "Saved the state of the current run", color, 5000);
                        }
                    } else {
                        // no saves for instant resets
                        DataManager::RemoveCurrentSaveFile();
                    }
                }
            }

            float buttonWidth = UI::GetItemRect().z;

            UI::SameLine();

            UI::BeginDisabled(!IsRunning || IsSwitchingMap);

            if (RunConfig.Category == RMC::Category::Custom) {
                if (UI::OrangeButton(Icons::Refresh)) {
                    startnew(CoroutineFunc(Reset));
                }

                UI::SameLine();

                if (UI::PurpleButton(Icons::Cog)) {
                    IsPaused = true;
                    Renderables::Add(EditSettingsModalDialog(this.Mode, this.RunConfig));
                }

                UI::SetItemTooltip("Edit run settings");
            } else if (UI::OrangeButton(Icons::Refresh + " Reset", vec2(buttonWidth, 0))) {
                startnew(CoroutineFunc(Reset));
            }

            UI::EndDisabled();

            UI::Separator();
        }

        RenderTimer();
        if (IS_DEV_MODE) UI::Text(RMC::FormatTimer(TotalTime));
        UI::Separator();
        RenderGoalMedal();
        RenderBelowGoalMedal();

        if (PluginSettings::RMC_DisplayGoalTimes) {
            RenderGoalTimes();
        }

        if (PluginSettings::RMC_DisplayPace) {
            RenderPace();
        }

        RenderCurrentMap();

#if TMNEXT
        RenderCustomSearchWarning();
#endif

        if (IsRunning && RenderButtons) {
            UI::Separator();
            RenderPlayingButtons();
        }
    }

    void RenderPace() {
        try {
            int goalPace = int(Math::Floor(float(TimeLimit) * GoalMedalCount / float(TotalTime)));
            UI::Text("Pace: " + goalPace);
        } catch {
            UI::Text("Pace: 0");
        }
    }

    bool get_IsRunValid() {
        return RunConfig.Category != RMC::Category::Custom && FreeSkipsUsed <= 1 && TotalTime < 61 * 60 * 1000;
    }

    void RenderCustomSearchWarning() {
        if ((IsRunning || IsStarting) && !IsRunValid) {
            UI::Separator();
            UI::Text("\\$fc0" + Icons::ExclamationTriangle + " \\$zInvalid for official leaderboards");

            if (RunConfig.Category == RMC::Category::Custom) {
                UI::SetItemTooltip("This run is using custom run settings, you will only get maps based on the settings you configured.");
            } else {
                UI::SetItemTooltip("This run's duration / skips used are impossible under normal settings.");
            }
        }
    }

    void RenderTimer() {
        UI::PushFont(Fonts::TimerFont);

        if (IsPaused || !IsRunning) {
            UI::TextDisabled(RMC::FormatTimer(TimeLeft));
        } else {
            UI::Text(RMC::FormatTimer(TimeLeft));
        }

        UI::PopFont();

        UI::Dummy(vec2(0, 8));

        if (PluginSettings::RMC_DisplayMapTimeSpent) {
            UI::PushFont(Fonts::HeaderSub);
            UI::Text(Icons::Map + " " + RMC::FormatTimer(TimeSpentMap));
            UI::SetItemTooltip("Time spent on this map");
            UI::PopFont();
        }

        if (IS_DEV_MODE) {
            if (IsRunning || TimeLeft > 0) {
                if (IsPaused) UI::Text("Timer paused");
                else UI::Text("Timer running");
            } else UI::Text("Timer ended");
        }
    }

    void RenderGoalMedal() {
        UI::Image(RMC::MedalTextures[RunConfig.GoalMedal], vec2(PluginSettings::RMC_ImageSize * 2 * UI::GetScale()));
        UI::SameLine();
        UI::AlignTextToImage(tostring(GoalMedalCount), Fonts::TimerFont);
    }

    void RenderBelowGoalMedal() {
        if (ModeHasBelowMedal) {
            UI::HPadding(int(25 * UI::GetScale()));
            UI::Image(RMC::MedalTextures[RunConfig.GoalMedal - 1], vec2(PluginSettings::RMC_ImageSize * 2 * UI::GetScale()));
            UI::SameLine();
            UI::AlignTextToImage(tostring(BelowMedalCount), Fonts::TimerFont);
        }
    }

    void RenderCurrentMap() {
        if (IsSwitchingMap && IsPaused) {
            UI::Separator();
            UI::AlignTextToFramePadding();
            UI::Text("Switching map...");
            UI::SameLine();

            if (UI::Button("Force switch")) {
                currentMap.SetStats(RMC::MapResult::Force_Switch, TimeLeft, TimeSpentMap, PBOnMap);
                startnew(CoroutineFunc(SwitchMap));
            }
        } else if (IsInited && TM::IsMapLoaded()) {
            if (InCurrentMap()) {
                if (!PluginSettings::RMC_DisplayCurrentMap) {
                    return;
                }

                UI::Separator();

                if (currentMap !is null) {
                    UI::ScrollingText(currentMap.Name);

                    if (PluginSettings::RMC_ShowAwards) {
                        UI::SameLine();
                        UI::Text("\\$db4" + Icons::Trophy + "\\$z " + currentMap.AwardCount);
                    }

                    UI::TextDisabled("by " + currentMap.Username);

                    if (PluginSettings::RMC_DisplayMapDate) {
                        UI::TextDisabled(Time::FormatString("%F", currentMap.UpdatedAtTimestamp));
                    }

#if TMNEXT
                    if (PluginSettings::RMC_PrepatchTagsWarns && currentMap.IsPrepatch) {
                        PrepatchMapTag@ tag = currentMap.PrepatchTag;

                        UI::Text("\\$f80" + Icons::ExclamationTriangle + "\\$z " + tag.title);
                        UI::SetItemTooltip(tag.reason + (IS_DEV_MODE ? ("\nExeBuild: " + currentMap.ExeBuild) : ""));
                    }

                    if (RunConfig.InvalidateGhosts && IsMapInvalidated) {
                        UI::Text("\\$f80" + Icons::ExclamationTriangle + "\\$z Invalidated map");
                        if (UI::BeginItemTooltip()) {
                            UI::Text("You have watched a ghost on this map, you won't be able to get any remaining medals.");
                            UI::NewLine();

                            if (RunConfig.Category == RMC::Category::Custom || this.Mode == RMC::GameMode::Objective) {
                                UI::Text("You can edit the run settings and disable \"Disallow watching ghosts\" to continue playing the map.");
                            } else {
                                UI::Text("You will have to skip it or stop the run.");
                            }

                            UI::EndTooltip();
                        }
                    }
#endif

                    if (PluginSettings::RMC_EditedMedalsWarns && RunConfig.CalculateMedals && AreGoalMedalsEdited()) {
                        UI::Text("\\$f80" + Icons::ExclamationTriangle + "\\$z Edited Medals");

                        if (UI::BeginItemTooltip()) {
                            UI::Text("The map has medal times that differ from the default. The plugin will use the default times instead.");

                            if (!PluginSettings::RMC_DisplayGoalTimes) {
                                UI::NewLine();
                                UI::Text("You can enable \"Display goal times\" in the settings or use the \"Default Medals\" plugin to see the times.");
                            }
                            UI::EndTooltip();
                        }
                    }

                    if (PluginSettings::RMC_TagsLength != 0) {
                        if (currentMap.Tags.IsEmpty()) {
                            UI::TextDisabled("No tags");
                        } else {
                            uint tagsRender = Math::Min(currentMap.Tags.Length, PluginSettings::RMC_TagsLength);

                            for (uint i = 0; i < tagsRender; i++) {
                                if (tagsRender > 1 && i == tagsRender - 1) {
                                    float tagWidth = UI::MeasureButton(currentMap.Tags[i].Name).x;

                                    if (tagWidth >= UI::GetContentRegionAvail().x) {
                                        UI::NewLine();
                                    }
                                }

                                Render::MapTag(currentMap.Tags[i]);
                                UI::SameLine();
                            }

                            UI::NewLine();
                        }
                    }
                } else {
                    UI::TextDisabled("Map info unavailable");
                }
            } else {
                UI::Separator();
                UI::Text("\\$f30" + Icons::ExclamationTriangle + " \\$zLoaded map is not the one we got.");
                UI::Text("Please return to the correct map.");

                UI::BeginDisabled(TM::IsLoadingMap);

                if (UI::Button("Return to map")) {
                    startnew(CoroutineFunc(ReturnToMap));
                }

                UI::EndDisabled();

                UI::SameLine();

                if (UI::Button("Force Switch")) {
                    currentMap.SetStats(RMC::MapResult::Force_Switch, TimeLeft, TimeSpentMap, PBOnMap);
                    startnew(CoroutineFunc(SwitchMap));
                }

                UI::SetItemTooltip("If returning to the map doesn't work, you can force switch instead.");
            }
        } else if (!IsStarting || (IsStarting && currentMap !is null && !TM::IsMapCorrect(currentMap.MapUid))) {
            UI::Separator();

            UI::BeginDisabled(TM::IsLoadingMap);

            if (UI::Button("Return to map")) {
                startnew(CoroutineFunc(ReturnToMap));
            }

            UI::EndDisabled();
        }
    }

    void RenderPlayingButtons() {
        if (InCurrentMap()) {
            if (!PluginSettings::RMC_AutoSwitch && GotGoalMedal) {
                NextMapButton();
            } else {
                PausePlayButton();
                UI::SameLine();
                SkipButtons();

                BrokenSkipButton();
            }

            if (IS_DEV_MODE) {
                DevButtons();
            }
        }
    }

    void PausePlayButton() {
        UI::BeginDisabled(IsSwitchingMap || !IsRunning || IsMapInvalidated);

        if (UI::Button((IsPaused ? Icons::HourglassO + Icons::Play : Icons::AnimatedHourglass + Icons::Pause))) {
            IsPaused = !IsPaused;
        }

        UI::EndDisabled();
    }

    void SkipButtons() {
        UI::BeginDisabled(IsSwitchingMap);

        if (!GotBelowMedal) {
            int skipsLeft = Math::Max(0, RunConfig.FreeSkips - FreeSkipsUsed);

            UI::BeginDisabled(skipsLeft == 0);

            if (UI::FlexButton(Icons::PlayCircleO + "Free Skip (" + skipsLeft + " left)")) {
                currentMap.SetStats(RMC::MapResult::Free_Skip, TimeLeft, TimeSpentMap, PBOnMap);
                FreeSkipsUsed++;
                DataManager::SaveCurrentRunData();
                Log::Trace("RMC: Skipping map");
                UI::ShowNotification("Please wait...");
                startnew(CoroutineFunc(SwitchMap));
            }

            UI::EndDisabled();

            UI::SetItemTooltip(
                "Free Skips are if the map is finishable but you still want to skip it for any reason.\n\n" +
                "Standard RMC rules allow 1 Free skip. If the map is broken, please use the button below instead."
            );
        } else if (ModeHasBelowMedal && UI::FlexButton(Icons::PlayCircleO + " Take " + tostring(Medals(RunConfig.GoalMedal - 1)) + " medal")) {
            currentMap.SetStats(RMC::MapResult::Below_Medal, TimeLeft, TimeSpentMap, PBOnMap);
            BelowMedalCount++;
            Log::Trace("RMC: Skipping map");
            UI::ShowNotification("Please wait...");
            startnew(CoroutineFunc(SwitchMap));
        }

        UI::EndDisabled();
    }

    void BrokenSkipButton() {
        UI::BeginDisabled(IsSwitchingMap);

        if (UI::OrangeButton(Icons::PlayCircleO + " Skip broken Map")) {
            if (!UI::IsOverlayShown()) UI::ShowOverlay();
            IsPaused = true;
            UnpauseOnExit = false;
            Renderables::Add(BrokenMapSkipWarnModalDialog(this));
        }

        UI::EndDisabled();
    }

    void NextMapButton() {
        UI::BeginDisabled(IsSwitchingMap);

        if (UI::GreenButton(Icons::Play + " Next map")) {
            Log::Trace("RMC: Next map");
            UI::ShowNotification("Please wait...");
            startnew(CoroutineFunc(SwitchMap));
        }

        UI::EndDisabled();
    }

    void DevButtons() {
        if (UI::RoseButton("-1min")) {
            TimeLeft = Math::Max(1*60*1000, TimeLeft - 1*60*1000);
        }

        UI::SameLine();

        if (UI::RoseButton("+1min")) {
            TimeLeft += (1*60*1000);
        }
    }

    void StartTimer() {
        IsRunning = true;

        if (GotBelowMedal && GotGoalMedal) GotBelowMedal = false;
        if (GotBelowMedal) GotBelowGoalMedalNotification();

        if (GotGoalMedal) {
            IsPaused = true;
            GotGoalMedalNotification();
        }

        startnew(CoroutineFunc(TimerYield));
        startnew(CoroutineFunc(PbLoop));
        startnew(CoroutineFunc(PreloadNextMap));
    }

    void SubmitToLeaderboard() {
#if TMNEXT
        if (IsRunValid) {
            RMCLeaderAPI::postRMC(GoalMedalCount, BelowMedalCount, RunConfig);
        }
#endif
    }

    void GameEndNotification() {
        string notificationText = "You got " + GoalMedalCount + " " + tostring(RunConfig.GoalMedal);

        if (ModeHasBelowMedal && BelowMedalCount > 0) {
            notificationText += " and " + BelowMedalCount + " " + tostring(Medals(RunConfig.GoalMedal - 1));
        }
        notificationText += " medals!";

        UI::ShowNotification("\\$0f0" + ModeName + " ended!", notificationText);
    }

    void GotGoalMedalNotification() {
        Log::Trace("RMC: Got the " + tostring(RunConfig.GoalMedal) + " medal!");
        if (PluginSettings::RMC_AutoSwitch) {
            UI::ShowNotification("\\$071" + Icons::Trophy + " You got the " + tostring(RunConfig.GoalMedal) + " medal!", "We're searching for another map...");
            startnew(CoroutineFunc(SwitchMap));
        } else {
            UI::ShowNotification("\\$071" + Icons::Trophy + " You got the " + tostring(RunConfig.GoalMedal) + " medal!", "Select 'Next map' to change the map");
        }
    }

    void GotBelowGoalMedalNotification() {
        Log::Trace("RMC: Got the " + tostring(Medals(RunConfig.GoalMedal - 1)) + " medal!");
        if (!GotBelowMedal)
            UI::ShowNotification(
                "\\$db4" + Icons::Trophy + " You got the " + tostring(Medals(RunConfig.GoalMedal - 1)) + " medal",
                "You can take the medal and skip the map"
            );
    }

    void TimerYield() {
        auto app = cast<CTrackMania>(GetApp());
        int lastUpdate = Time::Now;

        while (IsRunning) {
            yield();

            if (!IsPaused) {
                if (!InCurrentMap()) {
                    IsPaused = true;
                } else if (!IsRunning || TimeLeft == 0) {
                    IsRunning = false;
                    RMC::ShowTimer = false;

                    if (!UserEndedRun) {
                        currentMap.SetStats(RMC::MapResult::Timer, TimeLeft, TimeSpentMap, PBOnMap);
                        GameEndNotification();
                        DataManager::RemoveCurrentSaveFile();  // run ended on time -> no point in saving it as it can't be continued
                        DataManager::SaveRunToHistory();
                        startnew(CoroutineFunc(SubmitToLeaderboard));
                    }

                    if (PluginSettings::RMC_ExitMapOnEndTime) {
                        app.BackToMainMenu();
                    }
#if MP4
                } else if (PluginSettings::RMC_PauseWhenMenuOpen && TM::IsPauseMenuDisplayed()) {
                    Log::Info("Pause menu opened, paused timer!", true);
                    IsPaused = true;
                    UnpauseOnExit = true;
#endif
                } else {
                    int delta = Time::Now - lastUpdate;
                    TimeLeft -= delta;
                    TotalTime += delta;
                    TimeSpentMap += delta;
                }
            } else if (UnpauseOnExit && !TM::IsPauseMenuDisplayed()) {
                Log::Info("Pause menu closed, resuming timer!", true);
                UnpauseOnExit = false;
                IsPaused = false;
            }

            lastUpdate = Time::Now;
        }
    }

    uint get_GoalTime() {
        if (InCurrentMap()) {
            if (RunConfig.CalculateMedals && currentMap.IsMedalEdited(RunConfig.GoalMedal)) {
                return currentMap.GetDefaultMedalTime(RunConfig.GoalMedal);
            }

            return currentMap.GetMedalTime(RunConfig.GoalMedal);
        }

        return uint(-1);
    }

    uint get_BelowGoalTime() {
        if (ModeHasBelowMedal && InCurrentMap()) {
            Medals belowMedal = Medals(RunConfig.GoalMedal - 1);

            if (RunConfig.CalculateMedals && currentMap.IsMedalEdited(belowMedal)) {
                return currentMap.GetDefaultMedalTime(belowMedal);
            }

            return currentMap.GetMedalTime(belowMedal);
        }

        return uint(-1);
    }

    void PbLoop() {
        while (IsRunning) {
            yield();

            if (!GotGoalMedal && !IsMapInvalidated && InCurrentMap()) {
#if TMNEXT
                if (RunConfig.InvalidateGhosts && TM::IsWatchingOtherGhost()) {
                    IsPaused = true;
                    IsMapInvalidated = true;
                    Log::Warn("You can't watch ghosts while in a run! Map has been invalidated, you will have to skip it or stop the run.", true);
                    continue;
                }
#endif
                if (!IsPaused) {
                    uint score = TM::GetFinishScore();
                    bool inverse = TM::CurrentMapType() == MapTypes::Stunt;

                    if (score == uint(-1)) {
                        sleep(50);
                        continue;
                    }

                    if (RunConfig.UseNoRespawnTime && TM::CurrentMapType() == MapTypes::Race) {
                        uint noRespawnTime = TM::GetNoRespawnTime();

                        if (noRespawnTime != uint(-1)) {
                            score = Math::Min(score, noRespawnTime);
                        }
                    }

                    if (PBOnMap == -1 || (!inverse && int(score) < PBOnMap) || (inverse && int(score) > PBOnMap)) {
                        // PB
                        PBOnMap = score;
                        DataManager::SaveCurrentRunData();
                    }

                    if ((!inverse && score <= GoalTime) || (inverse && score >= GoalTime)) {
                        GoalMedalCount++;
                        IsPaused = true;
                        GotGoalMedalNotification();
                        currentMap.SetStats(RMC::MapResult::Medal, TimeLeft, TimeSpentMap, PBOnMap);
                        GotGoalMedal = true;
                        DataManager::SaveCurrentRunData();
                    } else if (ModeHasBelowMedal && !GotBelowMedal && ((!inverse && score <= BelowGoalTime) || (inverse && score >= BelowGoalTime))) {
                        GotBelowGoalMedalNotification();
                        GotBelowMedal = true;
                        DataManager::SaveCurrentRunData();
                    }
                }

                sleep(1000);
            }
        }
    }

    void PreloadNextMap() {
        if (IsPreloading) {
            return;
        }

        Log::Trace("[PreloadNextMap] Preloading a new map.");

        @nextMap = null;
        mapPicks.RemoveRange(0, mapPicks.Length);

        IsPreloading = true;

        while (IsStarting || IsRunning) {
            MX::MapInfo@ map = MX::GetRandomMap(RunConfig.CustomSearchFilters);

            if (map !is null) {
                if (RunConfig.SkipDuplicateMaps) {
                    if (playedMaps.Find(map) != -1) {
                        Log::Trace("Map has been played already, skipping...");
                        sleep(1000);
                        continue;
                    }
                }

                if (RunConfig.MapPicks) {
                    if (mapPicks.Find(map) > -1) {
                        sleep(1000);
                        continue;
                    }

                    map.PrecacheThumbnail();
                    mapPicks.InsertLast(map);
                    Log::Trace("[PreloadNextMap] Added " + map.toString() + " to preloaded map picks");

                    if (mapPicks.Length == 3) {
                        break;
                    }
                } else {
                    @nextMap = map;
                    Log::Trace("[PreloadNextMap] Preloaded " + nextMap.toString());
                    break;
                }
            }

            sleep(1000);
        }

        IsPreloading = false;
    }

    MX::MapInfo@ PickMap() {
        while (IsPreloading) {
            yield();
        }

        if ((!IsStarting && !IsRunning) || UserEndedRun) {
            return null;
        }

        PicksModalDialog@ picksDialog = PicksModalDialog(mapPicks);

#if DEPENDENCY_TWITCHBASE
        if (RunConfig.TwitchPicks) {
            TwitchPoll@ poll = TwitchPoll(mapPicks.Length, PluginSettings::RMC_PollDuration);
            @picksDialog = PollPicksModalDialog(mapPicks, poll, RunConfig.Vetoes > VetoesUsed);
        }
#endif
#if TMNEXT && DEPENDENCY_BETTERCHAT
        if (Mode == RMC::GameMode::Together && RunConfig.PlayersPicks) {
            GamePoll@ poll = GamePoll(mapPicks.Length, PluginSettings::RMC_PollDuration);
            @picksDialog = PollPicksModalDialog(mapPicks, poll, RunConfig.Vetoes > VetoesUsed);
        }
#endif

        Renderables::Add(picksDialog);

        while (!picksDialog.HasStarted) {
            yield();
        }

#if TMNEXT && DEPENDENCY_BETTERCHAT
        if (Mode == RMC::GameMode::Together && RunConfig.PlayersPicks) {
            BetterChat::SendChatMessage(Icons::Users + " Starting poll for the next map, send 1-" + mapPicks.Length + " to vote. Poll ends in " + PluginSettings::RMC_PollDuration + " seconds!");

            for (uint i = 0; i < mapPicks.Length; i++) {
                MX::MapInfo@ map = mapPicks[i];

                yield();
                BetterChat::SendChatMessage(tostring(i + 1) + " - " + map.toString() + (PluginSettings::RMC_IncludeRecordInfo ? (" | " + UI::FormatTime(map.AuthorTime, map.Type)) : "") + " | " + map.TagsText);
            }
        }
#endif

#if DEPENDENCY_TWITCHBASE
        if (PluginSettings::RMC_TwitchSendMessages && RunConfig.TwitchPicks && Twitch::UsernameChecked()) {
            Twitch::SendMessage(Twitch::GetUsername(), "Starting poll for the next map, send 1-" + mapPicks.Length + " to vote. Poll ends in " + PluginSettings::RMC_PollDuration + " seconds!");
        }
#endif

        bool notifiedVeto = false;

        while (!picksDialog.HasPicked) {
            yield();
            
            if (picksDialog.HasVetoedMap && !notifiedVeto) {
                notifiedVeto = true;
                VetoesUsed++;
                
#if DEPENDENCY_TWITCHBASE
                if (PluginSettings::RMC_TwitchSendMessages && RunConfig.TwitchPicks && Twitch::UsernameChecked()) {
                    Twitch::SendMessage(Twitch::GetUsername(), "Poll winner has been vetoed by " + Twitch::GetUsername() + "! Picking 2nd place");
                }
#endif
#if TMNEXT && DEPENDENCY_BETTERCHAT
                if (Mode == RMC::GameMode::Together && RunConfig.PlayersPicks) {
                    BetterChat::SendChatMessage("Poll winner has been vetoed! Picking 2nd place");
                }
#endif
            }
        }

#if DEPENDENCY_TWITCHBASE
        if (PluginSettings::RMC_TwitchSendMessages && RunConfig.TwitchPicks && Twitch::UsernameChecked() && picksDialog.picked !is null) {
            Twitch::SendMessage(Twitch::GetUsername(), "Poll has ended! Winner: " + picksDialog.picked.toString());
        }
#endif

        return picksDialog.picked;
    }

    void SwitchMap() {
        UnpauseOnExit = false;
        IsPaused = true;
        IsSwitchingMap = true;

        yield(150);

        if (nextMap is null && mapPicks.IsEmpty() && !IsPreloading) {
            // Shouldn't happen normally
            Log::Trace("[SwitchMap] Next map is null, preloading a new one.");
            PreloadNextMap();
        }

        while (IsPreloading) {
            yield();
        }

        if (RunConfig.MapPicks) {
            @nextMap = PickMap();

            if (nextMap is null) {
                return;
            }
        }

        if (!IsRunning && !IsStarting) {
            return;
        }

        Log::Trace("[SwitchMap] Switching map to " + nextMap.toString());

        Log::LoadingMapNotification(nextMap);
        DataManager::SaveMapToRecentlyPlayed(nextMap);
        await(startnew(TM::LoadMap, nextMap));

        @currentMap = nextMap;
        playedMaps.InsertLast(currentMap);
        startnew(CoroutineFunc(PreloadNextMap));

        Log::Trace("[SwitchMap] Waiting for map to be loaded.");

        while (!TM::IsMapLoaded()) {
            sleep(100);
        }

        Log::Trace("[SwitchMap] Map is loaded!");

        IsSwitchingMap = false;
        GotGoalMedal = false;
        GotBelowMedal = false;
        TimeSpentMap = 0;
        PBOnMap = -1;
        IsMapInvalidated = false;

        currentMap.TrackStats();

        Log::Trace("[SwitchMap] Waiting for player to be ready.");

        while (!TM::IsPlayerReady()) {
            yield();
        }

        Log::Trace("[SwitchMap] Player is ready, unpausing timer.");

        IsPaused = false;
    }
}