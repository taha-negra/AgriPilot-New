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
import { CreateFertilisantDto } from "./dto/create-fertilisant.dto";
import { UpdateFertilisantDto } from "./dto/update-fertilisant.dto";
import { FertilisantService } from "./fertilisant.service";

@ApiTags("fertilisants")
@Controller("fertilisants")
export class FertilisantController {
  constructor(private readonly fertilisantService: FertilisantService) {}

  @Post()
  @ApiBody({ type: CreateFertilisantDto })
  create(@Body() dto: CreateFertilisantDto) {
    return this.fertilisantService.create(dto);
  }

  @Get()
  findAll() {
    return this.fertilisantService.findAll();
  }

  @Get(":id")
  findOne(@Param("id", ParseIntPipe) id: number) {
    return this.fertilisantService.findOne(Number(id));
  }

  @Put(":id")
  @ApiBody({ type: UpdateFertilisantDto })
  update(@Param("id", ParseIntPipe) id: number, @Body() dto: UpdateFertilisantDto) {
    return this.fertilisantService.update(Number(id), dto);
  }

  @Delete(":id")
  remove(@Param("id", ParseIntPipe) id: number) {
    return this.fertilisantService.remove(Number(id));
  }
}
