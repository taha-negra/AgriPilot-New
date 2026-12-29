import { Module } from "@nestjs/common";
import { APP_GUARD, APP_INTERCEPTOR } from "@nestjs/core";
import { ExploitantModule } from "../../exploitant/exploitant.module";
import { JwtAuthGuard } from "./jwt-auth.guard";
import { OwnedListInterceptor } from "./owned-list.interceptor";
import { OwnershipGuard } from "./ownership.guard";
import { OwnershipService } from "./ownership.service";

/**
 * Protege toutes les routes de l'API. L'ordre des guards compte : on identifie
 * le compte (JwtAuthGuard) avant de verifier ses droits (OwnershipGuard).
 */
@Module({
  imports: [ExploitantModule],
  providers: [
    OwnershipService,
    { provide: APP_GUARD, useClass: JwtAuthGuard },
    { provide: APP_GUARD, useClass: OwnershipGuard },
    { provide: APP_INTERCEPTOR, useClass: OwnedListInterceptor },
  ],
})
export class AccessControlModule {}
