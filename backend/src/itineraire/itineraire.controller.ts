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
import { CreateItineraireDto } from "./dto/create-itineraire.dto";
import { UpdateItineraireDto } from "./dto/update-itineraire.dto";
import { ItineraireService } from "./itineraire.service";

@ApiTags("itineraires")
@Controller("itineraires")
@SharedData()
export class ItineraireController {
  constructor(private readonly itineraireService: ItineraireService) {}

  @Post()
  @ApiBody({ type: CreateItineraireDto })
  create(@Body() dto: CreateItineraireDto) {
    return this.itineraireService.create(dto);
  }

  @Get()
  findAll() {
    return this.itineraireService.findAll();
  }

  @Get(":id")
  findOne(@Param("id", ParseIntPipe) id: number) {
    return this.itineraireService.findOne(Number(id));
  }

  @Put(":id")
  @AdminOnly()
  @ApiBody({ type: UpdateItineraireDto })
  update(@Param("id", ParseIntPipe) id: number, @Body() dto: UpdateItineraireDto) {
    return this.itineraireService.update(Number(id), dto);
  }

  @Delete(":id")
  @AdminOnly()
  remove(@Param("id", ParseIntPipe) id: number) {
    return this.itineraireService.remove(Number(id));
  }
}
