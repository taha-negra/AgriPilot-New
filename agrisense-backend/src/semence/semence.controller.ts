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
import { CreateSemenceDto } from "./dto/create-semence.dto";
import { UpdateSemenceDto } from "./dto/update-semence.dto";
import { SemenceService } from "./semence.service";

@ApiTags("semences")
@Controller("semences")
export class SemenceController {
  constructor(private readonly semenceService: SemenceService) {}

  @Post()
  @ApiBody({ type: CreateSemenceDto })
  create(@Body() dto: CreateSemenceDto) {
    return this.semenceService.create(dto);
  }

  @Get()
  findAll() {
    return this.semenceService.findAll();
  }

  @Get(":id")
  findOne(@Param("id", ParseIntPipe) id: number) {
    return this.semenceService.findOne(Number(id));
  }

  @Put(":id")
  @ApiBody({ type: UpdateSemenceDto })
  update(@Param("id", ParseIntPipe) id: number, @Body() dto: UpdateSemenceDto) {
    return this.semenceService.update(Number(id), dto);
  }

  @Delete(":id")
  remove(@Param("id", ParseIntPipe) id: number) {
    return this.semenceService.remove(Number(id));
  }
}
