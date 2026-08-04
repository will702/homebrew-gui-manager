# Visuals & flowcharts

Generated diagrams and architecture references for humans, AI agents, and contributors.

## Gallery

### Architecture overview

![Architecture overview](images/architecture-overview.png)

SwiftUI views → AppModel → BrewService → CommandRunner → `brew` CLI, with a live console fed by command output.

### Feature map

![Feature map](images/features-map.png)

Sidebar surfaces: Installed, Outdated, Search, Leaves & Cleanup, Taps, Services, Doctor, plus Console / Settings.

### Command safety flow

![Command safety flow](images/command-safety-flow.png)

Destructive or mutating actions always pass through a confirm sheet that shows the exact `brew …` command before execution.

---

## Flowcharts (Mermaid)

GitHub renders these natively in Markdown.

### System architecture

```mermaid
flowchart LR
  subgraph ui [SwiftUI]
    Shell[AppShellView]
    Screens[Feature Screens]
    Console[ConsolePanel]
  end

  subgraph state [State]
    AppModel[AppModel]
    LogStore[CommandLogStore]
    Settings[AppSettings]
  end

  subgraph brewLayer [Brew Layer]
    BrewService[BrewService]
    Runner[CommandRunner]
    Path[BrewPathResolver]
  end

  CLI["brew CLI"]

  Shell --> Screens
  Shell --> Console
  Screens --> AppModel
  AppModel --> BrewService
  AppModel --> Settings
  BrewService --> Runner
  BrewService --> Path
  BrewService --> LogStore
  Runner --> CLI
  LogStore --> Console
```

### Read vs write paths

```mermaid
flowchart TB
  Action[User action] --> Kind{Read or mutate?}

  Kind -->|Read / list / search| Quiet[Quiet brew run]
  Quiet --> Decode[Parse JSON or text off UI path]
  Decode --> UIUpdate[Update tables / detail]

  Kind -->|Install / upgrade / uninstall / cleanup| Confirm[Confirm sheet with exact command]
  Confirm -->|Cancel| Idle[No-op]
  Confirm -->|Confirm| Stream[Exclusive streamed brew run]
  Stream --> Live[Append stdout/stderr to Console]
  Stream --> Refresh[Refresh affected lists]
```

### Installed packages data flow

```mermaid
sequenceDiagram
  participant User
  participant InstalledView
  participant BrewService
  participant brew as brew CLI

  User->>InstalledView: Open Installed
  InstalledView->>BrewService: listInstalled()
  par Fast list
    BrewService->>brew: list --formula --versions
    BrewService->>brew: list --cask --versions
    BrewService->>brew: list --pinned
  end
  brew-->>BrewService: name + version lines
  BrewService-->>InstalledView: [InstalledPackage]
  InstalledView-->>User: Table appears

  User->>InstalledView: Select row
  InstalledView->>BrewService: packageInfo(name)
  BrewService->>brew: info --json=v2 name
  brew-->>BrewService: JSON
  BrewService-->>InstalledView: Rich detail

  Note over InstalledView,brew: Outdated badges refresh in background via outdated --json=v2
```

### Package maintenance lifecycle

```mermaid
stateDiagram-v2
  [*] --> Discover: Search
  Discover --> Installed: brew install
  Installed --> Outdated: Newer version available
  Outdated --> Installed: brew upgrade
  Installed --> Pinned: brew pin
  Pinned --> Installed: brew unpin
  Installed --> Removed: brew uninstall
  Installed --> OrphanCheck: leaves / autoremove dry-run
  OrphanCheck --> Removed: brew autoremove
  Removed --> [*]
  Installed --> Healthy: brew doctor / cleanup
  Healthy --> Installed
```

### App navigation

```mermaid
flowchart TB
  Start([Launch]) --> Banner{brew found?}
  Banner -->|No| Missing[Brew missing banner → Settings / brew.sh]
  Banner -->|Yes| Split[NavigationSplitView]

  Split --> Installed
  Split --> Outdated
  Split --> Search
  Split --> Maintenance[Leaves and Cleanup]
  Split --> Taps
  Split --> Services
  Split --> Doctor
  Split --> Settings

  Split --- Console[Bottom Live Console]
```

---

## Source files

| Asset | Path |
|-------|------|
| Architecture PNG | [`docs/images/architecture-overview.png`](images/architecture-overview.png) |
| Features PNG | [`docs/images/features-map.png`](images/features-map.png) |
| Safety flow PNG | [`docs/images/command-safety-flow.png`](images/command-safety-flow.png) |
| App icon | [`Resources/Brand/AppIcon-512.png`](../Resources/Brand/AppIcon-512.png) |
