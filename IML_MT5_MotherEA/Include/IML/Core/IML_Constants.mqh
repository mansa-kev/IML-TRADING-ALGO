//+------------------------------------------------------------------+
//|                                                IML_Constants.mqh |
//|                                  Copyright 2026, MotherDEV Corp. |
//|                                             https://motherdev.ai |
//+------------------------------------------------------------------+
#property copyright "Copyright 2026, MotherDEV Corp."
#property link      "https://motherdev.ai"
#property version   "1.00"

#ifndef IML_CONSTANTS_MQH
#define IML_CONSTANTS_MQH

//--- System General Information
#define IML_SYSTEM_NAME          "IML MT5 MotherEA"
#define IML_SYSTEM_VERSION       "2.4.0"
#define IML_LOG_PREFIX           "[IML_MOTHER]"

//--- Magic Number Bounds
#define IML_MAGIC_MIN            1000000
#define IML_MAGIC_MAX            9999999
#define IML_DEFAULT_MAGIC        8812001

//--- Time Constants
#define IML_SECONDS_IN_MINUTE    60
#define IML_SECONDS_IN_HOUR      3600
#define IML_SECONDS_IN_DAY       86400

//--- Execution Speed limits
#define IML_MAX_RETRY_ATTEMPTS   5
#define IML_RETRY_DELAY_MS       200

//--- Buffer Sizes
#define IML_MAX_LOG_QUEUE_SIZE   1000
#define IML_MAX_HISTORIC_METRICS 5000

//--- Visual UI Constants
#define IML_FONT_FAMILY          "JetBrains Mono"
#define IML_COLOR_BACKGROUND     0x0A0B0D // Dark charcoal background
#define IML_COLOR_ACCENT         0x4338CA // Indigo accent
#define IML_COLOR_TEXT           0xE2E8F0 // Cool slate text
#define IML_COLOR_GREEN          0x10B981 // Emerald green
#define IML_COLOR_RED            0xEF4444 // Vivid red

#endif // IML_CONSTANTS_MQH
