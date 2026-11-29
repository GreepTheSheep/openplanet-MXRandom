MainWindow mainMenu;
RMCWindow rmcMenu;
DebugWindow debugMenu;
StatsWindow statsMenu;

void RenderMenu() {
#if TMNEXT
    if (!HAS_PERMISSIONS) return;
#endif
    if (UI::BeginMenu(MX_COLOR_STR + Icons::Random + " \\$z" + SHORT_MX + " Randomizer" + (MX::APIDown ? " \\$f00" + Icons::Server : ""))) {
        if (MX::APIDown && !IS_DEV_MODE) {
            if (!MX::APIRefreshing) {
                UI::Text("\\$fc0" + Icons::ExclamationTriangle + " \\$z" + MX_NAME + " is not responding. It might be down.");
                if (UI::Button("Retry")) {
                    startnew(MX::FetchAPIData);
                }
            } else {
                UI::TextDisabled(Icons::AnimatedHourglass + " Loading...");
            }
        } else {
            if (TM::CurrentTitlePack() == "") {
                UI::TextDisabled("You must select a title pack first.");
            } else {
#if TMNEXT
                if (Permissions::PlayLocalMap()) {
#endif
                    if (UI::MenuItem(Icons::Play + " Quick map")) {
                        startnew(MX::LoadRandomMap, false);
                    }
                    UI::SetItemTooltip("This will open a random map from " + MX_NAME + ".");

                    if (UI::MenuItem(Icons::Play + " Quick map (with filters)")) {
                        startnew(MX::LoadRandomMap, true);
                    }
                    UI::SetItemTooltip("This will open a random map from " + MX_NAME + " based on the filters applied in the settings.");

                    if (UI::MenuItem(MX_COLOR_STR + Icons::Random + " \\$zMain Menu", "", mainMenu.IsOpened)) {
                        mainMenu.Toggle();
                    }
                    UI::Separator();
                    if (UI::MenuItem(MX_COLOR_STR + Icons::ClockO + " \\$zRandom Map Challenge", "", rmcMenu.IsOpened)) {
                        rmcMenu.Toggle();
                    }
#if TMNEXT
                } else {
                    UI::Text(Icons::TimesCircle + " You don't have the permissions to play local maps");
                }
#endif
            }
        }
        UI::EndMenu();
    }
}

void RenderInterface() {
#if TMNEXT
    if (!HAS_PERMISSIONS) return;
#endif
    mainMenu.Render();
    debugMenu.Render();
    statsMenu.Render();
}

void Render() {
#if TMNEXT
    if (!HAS_PERMISSIONS) return;
#endif
    rmcMenu.Render();
    Renderables::Render();
    RMC::RenderPollPreview();
}

vec2 openplanetBarSize;

void RenderMenuMain() {
    openplanetBarSize = UI::GetWindowSize();
}

UI::InputBlocking OnKeyPress(bool down, VirtualKey key) {
#if TMNEXT
    if (!HAS_PERMISSIONS) return UI::InputBlocking::DoNothing;
#endif

    if (PluginSettings::ListeningForKey) {
        PluginSettings::AssignHotkey(key);
        return UI::InputBlocking::Block;
    }

    if (key == PluginSettings::S_QuickMapKey || key == PluginSettings::S_QuickMapFiltersKey) {
        if (!ShouldLoadRandomMap()) {
            return UI::InputBlocking::DoNothing;
        }

        bool withFilters = key == PluginSettings::S_QuickMapFiltersKey;
        startnew(MX::LoadRandomMap, withFilters);
        return UI::InputBlocking::Block;
    }

    if (key == PluginSettings::S_WindowToggle) {
        rmcMenu.Toggle();
        return UI::InputBlocking::Block;
    }

    if (key == PluginSettings::S_HighlightMap) {
        RMC::currentRun.HighlightCurrentMap();
        return UI::InputBlocking::Block;
    }

    return UI::InputBlocking::DoNothing;
}

bool ShouldLoadRandomMap() {
    if (MX::APIDown || MX::RandomMapIsLoading) {
        return false;
    }

    if (RMC::currentRun.IsRunning || RMC::currentRun.IsStarting) {
        return false;
    }

    if (UI::WantCaptureKeyboard()) {
        return false;
    }

    if (TM::IsInServer()) {
        return false;
    }

    return true;
}

void OnDestroyed() {
#if TMNEXT && DEPENDENCY_BETTERCHAT
    Chat::UnregisterChatListener();
#endif
#if DEPENDENCY_TWITCHBASE
    if (g_twitchId > 0) Twitch::Unregister(g_twitchId);
#endif
}

void OnDisabled() {
#if TMNEXT && DEPENDENCY_BETTERCHAT
    Chat::UnregisterChatListener();
#endif

#if DEPENDENCY_TWITCHBASE
    if (g_twitchId > 0) Twitch::Unregister(g_twitchId);
#endif
}

bool g_settingsDirty = false;

void SettingsLoop() {
    while (true) {
        sleep(2500);
        
        if (g_settingsDirty) {
            PluginSettings::SaveSettings();
            g_settingsDirty = false;
        }
    }
}
void Main() {
    PluginSettings::LoadSettings();
    startnew(SettingsLoop);

#if TMNEXT
    if (!HAS_PERMISSIONS) {
        Log::Error("You need Club / Standard access to use this plugin!", true);
        return;
    }

    startnew(RMCLeaderAPI::FetchAccountId);
#if TMNEXT && DEPENDENCY_BETTERCHAT
    Chat::RegisterChatListener();
#endif
#endif

    Fonts::Load();

    DataManager::EnsureSaveFileFolderPresent();
    DataManager::ConvertSaves();

    await(startnew(MX::FetchAPIData));

    if (DataJson.GetType() == Json::Type::Null) {
        if (DataJsonFromDataFolder.GetType() != Json::Type::Null) {
            DataManager::InitData(false);
            DataJson = DataJsonFromDataFolder;
            DataManager::SaveData();
            IO::Delete(DATA_JSON_LOCATION_DATADIR);
        } else if (DataJsonOldVersion.GetType() == Json::Type::Null) {
            DataManager::InitData();
            UI::ShowNotification("\\$afa" + Icons::InfoCircle + " Thanks for installing " + PLUGIN_NAME + "!","No data file was detected, that means it's your first install. Welcome!", 15000);
        } else {
            if (Versioning::IsVersion1(DataJsonOldVersion["version"])) {
                Log::Trace("Data JSON old version is " + Json::Write(DataJsonOldVersion["version"]) + ", showing migration wizard");
                Renderables::Add(DataMigrationWizardModalDialog());
            }
        }

        // Migration is not needed
        Migration::MigratedToMX2 = true;
    } else {
        DataManager::CheckData();

        if (!Migration::MigratedToMX2) {
            Migration::MigrateMX1Settings();

            if (DataManager::IsDataMX2()) {
                // Setting didn't save after migrating, we can ignore
                Migration::MigratedToMX2 = true;
            } else {
                MX2MigrationWizardModalDialog migrationDialog = MX2MigrationWizardModalDialog();
                Renderables::Add(migrationDialog);

                while (!migrationDialog.migrationCompleted && !Migration::v2_requestError) {
                    yield();
                }

                if (migrationDialog.migrationCompleted) {
                    Migration::MigratedToMX2 = true;
                }
            }
        }
    }

    if (RunHistoryJson.GetType() == Json::Type::Null) {
        RunHistoryJson = Json::Array();
    }

#if DEPENDENCY_NADEOSERVICES
    MXNadeoServicesGlobal::LoadNadeoLiveServices();
#endif

    while (!rmcMenu.IsOpened) {
        yield();
    }

#if TMNEXT
    startnew(MX::GetImpossibleMaps);
#endif

    RMC::FetchConfig();
}
