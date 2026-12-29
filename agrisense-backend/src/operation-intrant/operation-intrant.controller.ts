import {
  Body,
  Controller,
  Delete,
  Get,
  Param,
  ParseIntPipe,
  Post,
  Put,
} from "@nestjs/common";
import { ApiBody, ApiTags } from "@nestjs/swagger";
import {
  OwnedList,
  OwnedParams,
  RequireOwned,
} from "../common/auth/access.decorators";
import { CreateOperationIntrantDto } from "./dto/create-operation-intrant.dto";
import { UpdateOperationIntrantDto } from "./dto/update-operation-intrant.dto";
import { OperationIntrantService } from "./operation-intrant.service";

@ApiTags("operation-intrant")
@Controller("operation-intrant")
@OwnedParams({ id: "operationIntrant" })
export class OperationIntrantController {
  constructor(
    private readonly operationIntrantService: OperationIntrantService,
  ) {}

  @Post()
  @RequireOwned("body", "id_operation")
  @ApiBody({ type: CreateOperationIntrantDto })
  create(@Body() dto: CreateOperationIntrantDto) {
    return this.operationIntrantService.create(dto);
  }

  @Get()
  @OwnedList("operation", "id_operation")
  findAll() {
    return this.operationIntrantService.findAll();
  }

  @Get("operation/:idOperation")
  findByOperation(@Param("idOperation") idOperation: string) {
    return this.operationIntrantService.findByOperation(Number(idOperation));
  }

  @Get(":id")
  findOne(@Param("id", ParseIntPipe) id: number) {
    return this.operationIntrantService.findOne(Number(id));
  }

  @Put(":id")
  @ApiBody({ type: UpdateOperationIntrantDto })
  update(@Param("id", ParseIntPipe) id: number, @Body() dto: UpdateOperationIntrantDto) {
    return this.operationIntrantService.update(Number(id), dto);
  }

  @Delete(":id")
  remove(@Param("id", ParseIntPipe) id: number) {
    return this.operationIntrantService.remove(Number(id));
  }
}
