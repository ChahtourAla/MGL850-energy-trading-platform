import {MarketAdminController} from './market-admin.controller.js';
import {MarketAdminService} from './market-admin.service.js';
import {MarketAdminGuard} from './market-admin.guard.js';
import {Module} from '@nestjs/common';
import {ConfigModule} from '@nestjs/config';
import {TradingApiAdminGuard} from '../trading-api/trading-api-admin.guard.js';
import {MarketRunsController} from './market-runs.controller.js';
import {MarketRunsService} from './market-runs.service.js';
@Module({imports:[ConfigModule],controllers:[MarketRunsController,MarketAdminController],providers:[MarketRunsService,TradingApiAdminGuard,MarketAdminService,MarketAdminGuard]})
export class MarketRunsModule {}
