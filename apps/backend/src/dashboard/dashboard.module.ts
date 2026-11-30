import { HederaProofController } from './hedera-proof.controller.js';
import { Module } from '@nestjs/common';
import { ConfigModule } from '@nestjs/config';
import { PrismaModule } from '../prisma/prisma.module.js';
import { TradingApiAdminGuard } from '../trading-api/trading-api-admin.guard.js';

import { DailyMarketCoverageController } from './daily-market-coverage.controller.js';
import { DashboardController } from './dashboard.controller.js';
import { TradingHistoryController } from './trading-history.controller.js';
import { WalletController } from './wallet.controller.js';
import { MatchingController } from './matching.controller.js';
import { LifecycleController } from './lifecycle.controller.js';

@Module({
  imports: [ConfigModule, PrismaModule],
  controllers: [HederaProofController,
    DailyMarketCoverageController,
    DashboardController,
    TradingHistoryController,
    WalletController,
    MatchingController,
    LifecycleController,
  ],
  providers: [TradingApiAdminGuard],
})
export class DashboardModule {}
