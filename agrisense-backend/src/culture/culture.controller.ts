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
import { AdminOnly, SharedData } from "../common/auth/access.decorators";
import { CreateCultureDto } from "./dto/create-culture.dto";
import { UpdateCultureDto } from "./dto/update-culture.dto";
import { CultureService } from "./culture.service";

@ApiTags("cultures")
@Controller("cultures")
@SharedData()
export class CultureController {
  constructor(private readonly cultureService: CultureService) {}

  @Post()
  @ApiBody({ type: CreateCultureDto })
  create(@Body() dto: CreateCultureDto) {
    return this.cultureService.create(dto);
  }

  @Get()
  findAll() {
    return this.cultureService.findAll();
  }

  @Get(":id")
  findOne(@Param("id", ParseIntPipe) id: number) {
    return this.cultureService.findOne(Number(id));
  }

  @Put(":id")
  @AdminOnly()
  @ApiBody({ type: UpdateCultureDto })
  update(@Param("id", ParseIntPipe) id: number, @Body() dto: UpdateCultureDto) {
    return this.cultureService.update(Number(id), dto);
  }

  @Delete(":id")
  @AdminOnly()
  remove(@Param("id", ParseIntPipe) id: number) {
    return this.cultureService.remove(Number(id));
  }
}
