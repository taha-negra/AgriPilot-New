import {
  Body,
  Controller,
  Delete,
  Get,
  Param,
  ParseIntPipe,
  Post,
  Put,
  Query,
} from "@nestjs/common";
import { ApiBody, ApiTags } from "@nestjs/swagger";
import {
  OwnedList,
  OwnedParams,
  RequireOwned,
} from "../common/auth/access.decorators";
import { CreateOperationDto } from "./dto/create-operation.dto";
import { UpdateOperationDto } from "./dto/update-operation.dto";
import { OperationService } from "./operation.service";

@ApiTags("operations")
@Controller("operations")
@OwnedParams({ id: "operation" })
export class OperationController {
  constructor(private readonly operationService: OperationService) {}

  @Post()
  @RequireOwned("body", "id_parcelle", "id_operation_planifiee")
  @ApiBody({ type: CreateOperationDto })
  create(@Body() dto: CreateOperationDto) {
    return this.operationService.create(dto);
  }

  @Get()
  @OwnedList("parcelle", "id_parcelle")
  findAll() {
    return this.operationService.findAll();
  }

  @Get("parcelle/:idParcelle")
  findByParcelle(
    @Param("idParcelle") idParcelle: string,
    @Query("origine") origine?: string,
  ) {
    return this.operationService.findByParcelle(Number(idParcelle), origine);
  }

  @Get("exploitation/:idExploitation")
  findByExploitation(
    @Param("idExploitation") idExploitation: string,
    @Query("origine") origine?: string,
  ) {
    return this.operationService.findByExploitation(
      Number(idExploitation),
      origine,
    );
  }

  @Get("exploitation/:idExploitation/calendrier-reel")
  calendrierReel(@Param("idExploitation") idExploitation: string) {
    return this.operationService.findByExploitation(
      Number(idExploitation),
      "realisation",
    );
  }

  @Get("exploitation/:idExploitation/historique")
  historique(@Param("idExploitation") idExploitation: string) {
    return this.operationService.findByExploitation(
      Number(idExploitation),
      "realisation",
    );
  }

  @Get("plan/:idPlan")
  findByPlan(@Param("idPlan") idPlan: string) {
    return this.operationService.findByPlan(Number(idPlan));
  }

  @Get(":id/calculate-cost")
  calculateOperationCost(@Param("id", ParseIntPipe) id: number) {
    return this.operationService.calculateOperationCost(Number(id));
  }

  @Get(":id")
  findOne(@Param("id", ParseIntPipe) id: number) {
    return this.operationService.findOne(Number(id));
  }

  @Put(":id")
  @ApiBody({ type: UpdateOperationDto })
  update(@Param("id", ParseIntPipe) id: number, @Body() dto: UpdateOperationDto) {
    return this.operationService.update(Number(id), dto);
  }

  @Delete(":id")
  remove(@Param("id", ParseIntPipe) id: number) {
    return this.operationService.remove(Number(id));
  }
}
