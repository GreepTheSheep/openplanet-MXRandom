class RunSettings {
    RMC::Category Category = RMC::Category::Standard;
    Medals GoalMedal = Medals::Author;
    int MaxTimer;
    int FreeSkips;
    int RMO_Goal;
    int RMS_TimeBack;
    int Vetoes;
    bool CustomSearchFilters;
    bool InvalidateGhosts;
    bool UseNoRespawnTime;
    bool SkipDuplicateMaps;
    bool SkipUnbeatenMedals;
    bool SkipUnbeatenMaps;
    bool CalculateMedals;
    bool FilterLowEffort;
    bool FilterUntagged;
    bool MapPicks;
    bool TwitchPicks;
    bool PlayersPicks;

    RunSettings() { }

    RunSettings(RMC::GameMode mode) {
        Category            = PluginSettings::SelectedCategory;
        GoalMedal           = PluginSettings::GoalMedal;
        CustomSearchFilters = PluginSettings::CustomSearchFilters;
        InvalidateGhosts    = PluginSettings::InvalidateGhosts;
        UseNoRespawnTime    = PluginSettings::UseNoRespawnTime;
        SkipDuplicateMaps   = PluginSettings::SkipDuplicateMaps;
        SkipUnbeatenMedals  = PluginSettings::SkipUnbeatenMedals;
        SkipUnbeatenMaps    = PluginSettings::SkipUnbeatenMaps;
        CalculateMedals     = PluginSettings::CalculateMedals;
        FilterLowEffort     = PluginSettings::FilterLowEffort;
        FilterUntagged      = PluginSettings::FilterUntagged;
        MapPicks            = PluginSettings::MapPicks;
        TwitchPicks         = PluginSettings::TwitchPicks;
        Vetoes              = PluginSettings::Vetoes;

        switch (mode) {
            case RMC::GameMode::Challenge:
                MaxTimer = PluginSettings::RMC_MaxTimer;
                FreeSkips = PluginSettings::RMC_FreeSkips;

                break;
            case RMC::GameMode::Survival:
                MaxTimer = PluginSettings::RMS_MaxTimer;
                RMS_TimeBack = PluginSettings::RMS_TimeBack;

                break;
            case RMC::GameMode::Together:
                MaxTimer = PluginSettings::RMT_MaxTimer;
                FreeSkips = PluginSettings::RMT_FreeSkips;
                PlayersPicks = PluginSettings::PlayersPicks;

                break;
            case RMC::GameMode::Objective:
                RMO_Goal = PluginSettings::RMO_Goal;

                break;
            default:
                break;
        }
    }

    RunSettings(Json::Value@ json) {
        Category            = RMC::Category(int(json["Category"]));
        GoalMedal           = Medals(int(json["GoalMedal"]));
        CustomSearchFilters = json["CustomSearchFilters"];
        InvalidateGhosts    = json["InvalidateGhosts"];
        UseNoRespawnTime    = json["UseNoRespawnTime"];
        SkipDuplicateMaps   = json["SkipDuplicateMaps"];
        SkipUnbeatenMedals  = json["SkipUnbeatenMedals"];
        SkipUnbeatenMaps    = json["SkipUnbeatenMaps"];
        CalculateMedals     = json["CalculateMedals"];
        FilterLowEffort     = json["FilterLowEffort"];
        FilterUntagged      = json["FilterUntagged"];
        MaxTimer            = json["MaxTimer"];
        FreeSkips           = json["FreeSkips"];
        RMS_TimeBack        = json["RMS_TimeBack"];
        RMO_Goal            = json["RMO_Goal"];
        MapPicks            = json.Get("MapPicks", false);
        TwitchPicks         = json.Get("TwitchPicks", false);
        PlayersPicks        = json.Get("PlayersPicks", false);
        Vetoes              = json.Get("Vetoes", 0);
    }

    Json::Value ToJson() {
        Json::Value json = Json::Object();

        json["Category"]            = Category;
        json["GoalMedal"]           = GoalMedal;
        json["CustomSearchFilters"] = CustomSearchFilters;
        json["InvalidateGhosts"]    = InvalidateGhosts;
        json["UseNoRespawnTime"]    = UseNoRespawnTime;
        json["SkipDuplicateMaps"]   = SkipDuplicateMaps;
        json["SkipUnbeatenMedals"]  = SkipUnbeatenMedals;
        json["SkipUnbeatenMaps"]    = SkipUnbeatenMaps;
        json["CalculateMedals"]     = CalculateMedals;
        json["FilterLowEffort"]     = FilterLowEffort;
        json["FilterUntagged"]      = FilterUntagged;
        json["MapPicks"]            = MapPicks;
        json["TwitchPicks"]         = TwitchPicks;
        json["PlayersPicks"]        = PlayersPicks;
        json["MaxTimer"]            = MaxTimer;
        json["FreeSkips"]           = FreeSkips;
        json["RMS_TimeBack"]        = RMS_TimeBack;
        json["RMO_Goal"]            = RMO_Goal;
        json["Vetoes"]              = Vetoes;

        return json;
    }
}
