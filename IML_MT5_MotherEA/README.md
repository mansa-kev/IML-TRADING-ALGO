# IML MT5 MotherEA

This repository contains the complete MQL5-compatible project structure for the **IML MT5 MotherEA** (Expert Advisor) system. This system is designed as a modular, low-latency, and risk-governed automated trading framework for MetaTrader 5.

## Project Structure

```
IML_MT5_MotherEA/
├── Experts/
│   └── IML_MotherEA.mq5           # Main Expert Advisor Entry Point
├── Include/
│   └── IML/
│       ├── Core/                  # Core Utilities & System Foundation
│       │   ├── IML_Config.mqh     # EA Configuration parameters and Inputs
│       │   ├── IML_Types.mqh      # Custom structures, enums, and types
│       │   ├── IML_Constants.mqh  # Global constant declarations
│       │   ├── IML_Logger.mqh     # Diagnostic log rotation and file logger
│       │   ├── IML_StateStore.mqh # Global runtime memory state store
│       │   └── IML_Utilities.mqh  # Generic helper functions & math extensions
│       ├── Market/                # Market Analysis & Symbol Orchestration
│       │   ├── IML_BrokerSymbolMapper.mqh # Handles broker-specific suffixes/symbols
│       │   ├── IML_SessionEngine.mqh      # Operational trading sessions and hours clock
│       │   ├── IML_MarketData.mqh         # Order book, tick history, and spread trackers
│       │   ├── IML_SpreadMonitor.mqh      # High spread detection and threshold guards
│       │   └── IML_VWAP_Module.mqh        # Volume-Weighted Average Price calculator
│       ├── Engines/               # Core Trading Strategy Algorithms
│       │   ├── IML_PMOR_Engine.mqh # Proprietary Momentum/Oscillation Range engine
│       │   ├── IML_TMV_Engine.mqh  # Trend Momentum/Velocity evaluation
│       │   ├── IML_AMD_Engine.mqh  # Accumulation-Manipulation-Distribution algorithm
│       │   └── IML_SAE_Engine.mqh  # Statistical Arbitrage/Execution algorithm
│       ├── Governance/            # Operational Control & Rules Compliance
│       │   ├── IML_MiniGovernor.mqh     # Child strategy instance governor
│       │   ├── IML_MotherSupervisor.mqh # Master system coordinator and status gate
│       │   └── IML_RiskWarden.mqh       # Advanced risk management & drawdowns guard
│       ├── Execution/             # Trade Dispatch & Lifecycle Execution
│       │   ├── IML_ExecutionManager.mqh # Direct trade executor with retry logic
│       │   ├── IML_PositionManager.mqh  # Active trade monitoring & trailing stops
│       │   ├── IML_OrderBuilder.mqh     # Formulates MQL5 MqlTradeRequest packets
│       │   └── IML_TradeReconciler.mqh  # Reconciles execution states and slippage
│       ├── Analytics/             # Statistics & Performance Auditing
│       │   ├── IML_PerformanceTracker.mqh # Realtime win/loss/metrics auditor
│       │   ├── IML_EquityGuard.mqh        # Interactive equity drawdown protector
│       │   └── IML_HistoricalMetrics.mqh  # Historical trade audit logging
│       └── UI/                    # Chart Interfaces & Graphic Layouts
│           ├── IML_ChartObjects.mqh     # Handles labels, lines, and custom panels
│           ├── IML_DashboardPanel.mqh   # Full-scale interactive statistics dashboard
│           └── IML_TradeAnnotations.mqh # Visualized order entry/exit arrows & trails
└── Files/
    └── IML/
        ├── logs/                  # Directory for persistent file logger
        ├── reports/               # Directory for trade reports & analytics export
        └── state/                 # Directory for cold-reboot state caching
```

## System Entry Sequence

The EA utilizes a modular bootstrapper inside `IML_MotherEA.mq5`. During the `OnInit()` phase, the `IML_MotherSupervisor` coordinates initialization across all key modules:
1. **Core Verification**: Verification of connection state, symbol mapping, and config loading.
2. **State Recovery**: Restores memory state from the `Files/IML/state/` folder to prevent data-loss on platform restarts.
3. **Guard Activation**: `IML_RiskWarden` and `IML_EquityGuard` establish real-time equity checkpoints.
4. **Subsystems Startup**: Launches Market Data streams, Engines, and visual Dashboard renderers.

If any module fails during boot, the supervisor triggers an immediate abort protocol, logs the error, and unloads the EA safely using `OnInit()` failure codes (`INIT_FAILED`).
