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
import { CreateOperationMainOeuvreDto } from "./dto/create-operation-main-oeuvre.dto";
import { UpdateOperationMainOeuvreDto } from "./dto/update-operation-main-oeuvre.dto";
import { OperationMainOeuvreService } from "./operation-main-oeuvre.service";

@ApiTags("operation-main-oeuvre")
@Controller("operation-main-oeuvre")
@OwnedParams({ id: "operationMainOeuvre" })
export class OperationMainOeuvreController {
  constructor(
    private readonly operationMainOeuvreService: OperationMainOeuvreService,
  ) {}

  @Post()
  @RequireOwned("body", "id_operation")
  @ApiBody({ type: CreateOperationMainOeuvreDto })
  create(@Body() dto: CreateOperationMainOeuvreDto) {
    return this.operationMainOeuvreService.create(dto);
  }

  @Get()
  @OwnedList("operation", "id_operation")
  findAll() {
    return this.operationMainOeuvreService.findAll();
  }

  @Get("operation/:idOperation")
  findByOperation(@Param("idOperation") idOperation: string) {
    return this.operationMainOeuvreService.findByOperation(Number(idOperation));
  }

  @Put("ligne/:id")
  @ApiBody({ type: UpdateOperationMainOeuvreDto })
  updateLine(
    @Param("id", ParseIntPipe) id: number,
    @Body() dto: UpdateOperationMainOeuvreDto,
  ) {
    return this.operationMainOeuvreService.updateLine(Number(id), dto);
  }

  @Delete("ligne/:id")
  removeLine(@Param("id", ParseIntPipe) id: number) {
    return this.operationMainOeuvreService.removeLine(Number(id));
  }

  @Put(":idOperation/:cin")
  @ApiBody({ type: UpdateOperationMainOeuvreDto })
  update(
    @Param("idOperation") idOperation: string,
    @Param("cin") cin: string,
    @Body() dto: UpdateOperationMainOeuvreDto,
  ) {
    return this.operationMainOeuvreService.update(
      Number(idOperation),
      cin,
      dto,
    );
  }

  @Delete(":idOperation/:cin")
  remove(@Param("idOperation") idOperation: string, @Param("cin") cin: string) {
    return this.operationMainOeuvreService.remove(Number(idOperation), cin);
  }
}
