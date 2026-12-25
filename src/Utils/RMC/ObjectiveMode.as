class RMObjective : RMC {
    string get_ModeName() override { return "Random Map Objective"; }

    RMC::GameMode get_Mode() override {
        return RMC::GameMode::Objective;
    }

    int get_Skips() {
        return BelowMedalCount;
    }

    void set_Skips(int n) {
        BelowMedalCount = Math::Max(0, n);
    }

    bool get_ModeHasBelowMedal() override {
        return false;
    }

    void RenderPace() override { }

    void CheckSave() override { }

    void SubmitToLeaderboard() override { }

    void RenderCustomSearchWarning() override { }

    void RenderTimer() override {
        UI::PushFont(Fonts::TimerFont);

        if (IsPaused || !IsRunning) {
            UI::TextDisabled(RMC::FormatTimer(TotalTime));
        } else {
            UI::Text(RMC::FormatTimer(TotalTime));
        }

        UI::PopFont();

        UI::Dummy(vec2(0, 8));

        if (PluginSettings::RMC_DisplayMapTimeSpent) {
            UI::PushFont(Fonts::HeaderSub);

            UI::Text(Icons::Map + " " + RMC::FormatTimer(TimeSpentMap));
            UI::SetItemTooltip("Time spent on this map");

            UI::PopFont();
        }
    }

    void RenderGoalMedal() override {
        UI::Image(RMC::MedalTextures[RunConfig.GoalMedal], vec2(PluginSettings::RMC_ImageSize * 2 * UI::GetScale()));
        UI::SameLine();

        if (PluginSettings::RMC_ObjectiveMode_DisplayRemaininng) {
            UI::AlignTextToImage("-" + tostring(RunConfig.RMO_Goal - GoalMedalCount), Fonts::TimerFont);
            UI::SetItemTooltip("Remaining medals. Click to set to total count.");
        } else {
            UI::AlignTextToImage(tostring(GoalMedalCount) + " / " + tostring(RunConfig.RMO_Goal), Fonts::TimerFont);
            UI::SetItemTooltip("Medal count. Click to set to remaining medals.");
        }
        if (UI::IsItemClicked()) {
            PluginSettings::RMC_ObjectiveMode_DisplayRemaininng = !PluginSettings::RMC_ObjectiveMode_DisplayRemaininng;
        }
    }

    void RenderBelowGoalMedal() override {
        UI::HPadding(int(25 * UI::GetScale()));
        UI::Image(RMC::SkipTex, vec2(PluginSettings::RMC_ImageSize * 2 * UI::GetScale()));
        UI::SameLine();
        UI::AlignTextToImage(tostring(Skips), Fonts::TimerFont);
    }

    void SkipButtons() override {
        UI::BeginDisabled(IsSwitchingMap);

        if (UI::Button(Icons::PlayCircleO + " Skip")) {
            Skips += 1;
            currentMap.SetStats(RMC::MapResult::Skip, TimeLeft, TimeSpentMap, PBOnMap);
            Log::Trace("ObjectiveMode: Skipping map");
            UI::ShowNotification("Please wait...");
            startnew(CoroutineFunc(SwitchMap));
        }

        UI::EndDisabled();
    }

    void NextMapButton() override {
        UI::BeginDisabled(IsSwitchingMap);

        if (UI::GreenButton(Icons::Play + " Next map")) {
            Log::Trace("ObjectiveMode: Next map");
            UI::ShowNotification("Please wait...");
            startnew(CoroutineFunc(SwitchMap));
        }

        UI::EndDisabled();
    }

    void DevButtons() override {}

    void StartTimer() override {
        IsPaused = false;
        IsRunning = true;
        startnew(CoroutineFunc(TimerYield));
        startnew(CoroutineFunc(PbLoop));
        startnew(CoroutineFunc(PreloadNextMap));
    }

    void GotGoalMedalNotification() override {
        Log::Trace("ObjectiveMode: Got the " + tostring(RunConfig.GoalMedal) + " medal!");
        if (GoalMedalCount < RunConfig.RMO_Goal) {
            if (PluginSettings::RMC_AutoSwitch) {
                UI::ShowNotification("\\$071" + Icons::Trophy + " You got the " + tostring(RunConfig.GoalMedal) + " medal!", "We're searching for another map...");
                startnew(CoroutineFunc(SwitchMap));
            } else {
                UI::ShowNotification("\\$071" + Icons::Trophy + " You got the " + tostring(RunConfig.GoalMedal) + " medal!", "Select 'Next map' to change the map");
            }
        }
    }

    void GotBelowGoalMedalNotification() override {}

    void TimerYield() override {
        auto app = cast<CTrackMania>(GetApp());
        int lastUpdate = Time::Now;

        while (IsRunning) {
            yield();

            if (!IsPaused) {
                if (!InCurrentMap()) {
                    IsPaused = true;
                } else if (GoalMedalCount >= RunConfig.RMO_Goal) {
                    UI::ShowNotification("\\$071" + Icons::Trophy + " You got the " + tostring(RunConfig.GoalMedal) + " medal!", "You have reached your goal in " + RMC::FormatTimer(TotalTime));
                    DataManager::SaveRunToHistory();
                    IsRunning = false;
                    RMC::ShowTimer = false;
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
                    TotalTime += delta;
                    TimeSpentMap += delta;
                }
            } else if (UnpauseOnExit && !TM::IsPauseMenuDisplayed()) {
                UnpauseOnExit = false;
                IsPaused = false;
            }

            lastUpdate = Time::Now;
        }
    }

    void PbLoop() override {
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
                            score = Math::Min(score, TM::GetNoRespawnTime());
                        }
                    }

                    if (PBOnMap == -1 || (!inverse && int(score) < PBOnMap) || (inverse && int(score) > PBOnMap)) {
                        // PB
                        PBOnMap = score;
                    }

                    if ((!inverse && score <= GoalTime) || (inverse && score >= GoalTime)) {
                        GoalMedalCount++;
                        IsPaused = true;
                        GotGoalMedalNotification();
                        GotGoalMedal = true;
                        currentMap.SetStats(RMC::MapResult::Medal, TimeLeft, TimeSpentMap, PBOnMap);
                    }

                    sleep(1000);
                }
            }
        }
    }
}