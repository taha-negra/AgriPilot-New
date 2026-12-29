import {
  CallHandler,
  ExecutionContext,
  Injectable,
  NestInterceptor,
} from "@nestjs/common";
import { Reflector } from "@nestjs/core";
import { mergeMap, Observable } from "rxjs";
import { OWNED_LIST, OwnedListRule } from "./access.decorators";
import { OwnershipService } from "./ownership.service";

/** Applique `@OwnedList` : une liste globale ne renvoie que ses propres lignes. */
@Injectable()
export class OwnedListInterceptor implements NestInterceptor {
  constructor(
    private readonly reflector: Reflector,
    private readonly ownership: OwnershipService,
  ) {}

  intercept(context: ExecutionContext, next: CallHandler): Observable<unknown> {
    const rule = this.reflector.get<OwnedListRule | undefined>(
      OWNED_LIST,
      context.getHandler(),
    );
    if (!rule) return next.handle();
    const idExploitant = context.switchToHttp().getRequest().user.id;
    return next
      .handle()
      .pipe(
        mergeMap((rows) => this.ownership.keepOwned(idExploitant, rows, rule)),
      );
  }
}
