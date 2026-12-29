import {
  Body,
  Controller,
  Delete,
  Get,
  Param,
  Post,
  Put,
  Query,
} from "@nestjs/common";
import { ApiBody, ApiTags } from "@nestjs/swagger";
import {
  IgnoreOwnedFields,
  OwnedList,
  RequireOwned,
} from "../common/auth/access.decorators";
import { CreateMainOeuvreDto } from "./dto/create-main-oeuvre.dto";
import { UpdateMainOeuvreDto } from "./dto/update-main-oeuvre.dto";
import { MainOeuvreService } from "./main-oeuvre.service";

@ApiTags("main-oeuvre")
@Controller("main-oeuvre")
export class MainOeuvreController {
  constructor(private readonly mainOeuvreService: MainOeuvreService) {}

  @Post()
  @RequireOwned("body", "id_exploitation")
  @IgnoreOwnedFields("cin")
  @ApiBody({ type: CreateMainOeuvreDto })
  create(@Body() dto: CreateMainOeuvreDto) {
    return this.mainOeuvreService.create(dto);
  }

  @Get()
  @OwnedList("exploitation", "id_exploitation")
  findAll(
    @Query("type") type?: string,
    @Query("id_exploitation") idExploitation?: string,
    @Query("actif") actif?: string,
  ) {
    return this.mainOeuvreService.findAll(
      type,
      idExploitation ? Number(idExploitation) : undefined,
      actif,
    );
  }

  @Get("exploitation/:idExploitation")
  findByExploitation(
    @Param("idExploitation") idExploitation: string,
    @Query("type") type?: string,
  ) {
    return this.mainOeuvreService.findByExploitation(
      Number(idExploitation),
      type,
    );
  }

  @Get(":cin")
  findOne(@Param("cin") cin: string) {
    return this.mainOeuvreService.findOne(cin);
  }

  @Put(":cin/active")
  setActive(@Param("cin") cin: string, @Body() dto: { actif?: boolean }) {
    return this.mainOeuvreService.setActive(cin, dto.actif !== false);
  }

  @Put(":cin")
  @ApiBody({ type: UpdateMainOeuvreDto })
  update(@Param("cin") cin: string, @Body() dto: UpdateMainOeuvreDto) {
    return this.mainOeuvreService.update(cin, dto);
  }

  @Delete(":cin")
  remove(@Param("cin") cin: string) {
    return this.mainOeuvreService.remove(cin);
  }
}
