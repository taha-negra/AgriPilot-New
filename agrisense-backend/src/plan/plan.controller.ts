import {
  Body,
  Controller,
  Delete,
  Get,
  Param,
  ParseIntPipe,
  Patch,
  Post,
  Put,
} from "@nestjs/common";
import { ApiBody, ApiTags } from "@nestjs/swagger";
import { CreatePlanDto } from "./dto/create-plan.dto";
import { GeneratePlanDto } from "./dto/generate-plan.dto";
import { UpdatePlanDto } from "./dto/update-plan.dto";
import { PlanService } from "./plan.service";

@ApiTags("plans")
@Controller("plans")
export class PlanController {
  constructor(private readonly planService: PlanService) {}

  @Post()
  @ApiBody({ type: CreatePlanDto })
  create(@Body() dto: CreatePlanDto) {
    return this.planService.create(dto);
  }

  @Get()
  findAll() {
    return this.planService.findAll();
  }

  @Post("generer")
  @ApiBody({ type: GeneratePlanDto })
  generate(@Body() dto: GeneratePlanDto) {
    return this.planService.generateTechnicalPlan(dto);
  }

  @Post("generer-itineraire-suggere")
  @ApiBody({ type: GeneratePlanDto })
  generateSuggestedItinerary(@Body() dto: GeneratePlanDto) {
    return this.planService.generateTechnicalPlan(dto);
  }

  @Post("proposer-itineraire")
  @ApiBody({ type: GeneratePlanDto })
  proposeItinerary(@Body() dto: GeneratePlanDto) {
    return this.planService.generateTechnicalPlan(dto);
  }

  @Post("date-optimale")
  @ApiBody({ type: GeneratePlanDto })
  suggestOptimalDate(@Body() dto: GeneratePlanDto) {
    return this.planService.suggestOptimalStartDate(dto);
  }

  @Get("parcelle/:idParcelle/actif")
  findLatestGeneratedPlanByParcel(@Param("idParcelle") idParcelle: string) {
    return this.planService.findLatestGeneratedPlanByParcel(Number(idParcelle));
  }

  @Get("exploitation/:id/operations-a-faire")
  findOperationsToDoByExploitation(@Param("id", ParseIntPipe) id: number) {
    return this.planService.findOperationsToDoByExploitation(Number(id));
  }

  @Post("manuels")
  createManualPlan(@Body() dto: Record<string, any>) {
    return this.planService.createManualPlanning(dto);
  }

  @Post("creer-itineraire-manuel")
  createManualItinerary(@Body() dto: Record<string, any>) {
    return this.planService.createManualPlanning(dto);
  }

  @Patch("operations/:id")
  updatePlannedOperation(
    @Param("id", ParseIntPipe) id: number,
    @Body() dto: Record<string, any>,
  ) {
    return this.planService.updatePlannedOperation(Number(id), dto);
  }

  @Patch("operations/:id/dates")
  updatePlannedOperationDates(
    @Param("id", ParseIntPipe) id: number,
    @Body() dto: Record<string, any>,
  ) {
    return this.planService.updatePlannedOperation(Number(id), dto);
  }

  @Get("operations/:id/contexte-execution")
  findPlannedOperationExecutionContext(@Param("id", ParseIntPipe) id: number) {
    return this.planService.findPlannedOperationExecutionContext(Number(id));
  }

  @Patch("operations/:id/retirer")
  removePlannedOperation(@Param("id", ParseIntPipe) id: number) {
    return this.planService.retirePlannedOperation(Number(id));
  }

  @Patch("operations/:id/reinitialiser")
  resetPlannedOperation(@Param("id", ParseIntPipe) id: number) {
    return this.planService.resetPlannedOperation(Number(id));
  }

  @Patch("operations-manuelles/:id")
  updateManualPlannedOperation(
    @Param("id", ParseIntPipe) id: number,
    @Body() dto: Record<string, any>,
  ) {
    return this.planService.updatePlannedOperation(Number(id), dto);
  }

  @Delete("operations-manuelles/:id")
  deleteManualPlannedOperation(@Param("id", ParseIntPipe) id: number) {
    return this.planService.retirePlannedOperation(Number(id));
  }

  @Get("parcelle-culture/:idParcelleCulture")
  findByParcelleCulture(@Param("idParcelleCulture") idParcelleCulture: string) {
    return this.planService.findByParcelleCulture(Number(idParcelleCulture));
  }

  @Get(":id/operations")
  findGeneratedOperations(@Param("id", ParseIntPipe) id: number) {
    return this.planService.findGeneratedOperations(Number(id));
  }

  @Get(":id/operations/:operationId")
  findPlannedOperation(
    @Param("id", ParseIntPipe) id: number,
    @Param("operationId") operationId: string,
  ) {
    return this.planService.findPlannedOperationInPlan(
      Number(id),
      Number(operationId),
    );
  }

  @Get(":id/operations-suggerees-ajout")
  findSuggestedOperationsForAdd(@Param("id", ParseIntPipe) id: number) {
    return this.planService.findSuggestedOperationsForAdd(Number(id));
  }

  @Get(":id/options-operations-ajout")
  findOperationAddOptions(@Param("id", ParseIntPipe) id: number) {
    return this.planService.findSuggestedOperationsForAdd(Number(id));
  }

  @Post(":id/operations")
  addOperationToPlanning(
    @Param("id", ParseIntPipe) id: number,
    @Body() dto: Record<string, any>,
  ) {
    return this.planService.addPlannedOperation(Number(id), dto);
  }

  @Post(":id/operations-ajoutees")
  addOperationToSuggestedPlan(
    @Param("id", ParseIntPipe) id: number,
    @Body() dto: Record<string, any>,
  ) {
    return this.planService.addPlannedOperation(Number(id), dto);
  }

  @Post(":id/operations-manuelles")
  addOperationToManualPlan(
    @Param("id", ParseIntPipe) id: number,
    @Body() dto: Record<string, any>,
  ) {
    return this.planService.addPlannedOperation(Number(id), dto);
  }

  @Get(":id/stades")
  findGeneratedStages(@Param("id", ParseIntPipe) id: number) {
    return this.planService.findGeneratedStages(Number(id));
  }

  @Get(":id")
  findOne(@Param("id", ParseIntPipe) id: number) {
    return this.planService.findOne(Number(id));
  }

  @Put(":id")
  @ApiBody({ type: UpdatePlanDto })
  update(@Param("id", ParseIntPipe) id: number, @Body() dto: UpdatePlanDto) {
    return this.planService.update(Number(id), dto);
  }

  @Delete(":id")
  remove(@Param("id", ParseIntPipe) id: number) {
    return this.planService.remove(Number(id));
  }
}
