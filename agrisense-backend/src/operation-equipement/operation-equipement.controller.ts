import {
  Body,
  Controller,
  Delete,
  Get,
  Param,
  Post,
  Put,
} from "@nestjs/common";
import { ApiBody, ApiTags } from "@nestjs/swagger";
import { OwnedList, RequireOwned } from "../common/auth/access.decorators";
import { CreateOperationEquipementDto } from "./dto/create-operation-equipement.dto";
import { UpdateOperationEquipementDto } from "./dto/update-operation-equipement.dto";
import { OperationEquipementService } from "./operation-equipement.service";

@ApiTags("operation-equipement")
@Controller("operation-equipement")
export class OperationEquipementController {
  constructor(
    private readonly operationEquipementService: OperationEquipementService,
  ) {}

  @Post()
  @RequireOwned("body", "id_operation")
  @ApiBody({ type: CreateOperationEquipementDto })
  create(@Body() dto: CreateOperationEquipementDto) {
    return this.operationEquipementService.create(dto);
  }

  @Get()
  @OwnedList("operation", "id_operation")
  findAll() {
    return this.operationEquipementService.findAll();
  }

  @Get("operation/:idOperation")
  findByOperation(@Param("idOperation") idOperation: string) {
    return this.operationEquipementService.findByOperation(Number(idOperation));
  }

  @Put(":idOperation/:idEm")
  @ApiBody({ type: UpdateOperationEquipementDto })
  update(
    @Param("idOperation") idOperation: string,
    @Param("idEm") idEm: string,
    @Body() dto: UpdateOperationEquipementDto,
  ) {
    return this.operationEquipementService.update(
      Number(idOperation),
      Number(idEm),
      dto,
    );
  }

  @Delete(":idOperation/:idEm")
  remove(
    @Param("idOperation") idOperation: string,
    @Param("idEm") idEm: string,
  ) {
    return this.operationEquipementService.remove(
      Number(idOperation),
      Number(idEm),
    );
  }
}
