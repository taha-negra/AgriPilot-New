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
import { CreateFournisseurDto } from "./dto/create-fournisseur.dto";
import { UpdateFournisseurDto } from "./dto/update-fournisseur.dto";
import { FournisseurService } from "./fournisseur.service";

@ApiTags("fournisseurs")
@Controller("fournisseurs")
@OwnedParams({ id: "fournisseur" })
export class FournisseurController {
  constructor(private readonly fournisseurService: FournisseurService) {}

  @Post()
  @RequireOwned("body", "id_exploitant")
  @ApiBody({ type: CreateFournisseurDto })
  create(@Body() dto: CreateFournisseurDto) {
    return this.fournisseurService.create(dto);
  }

  @Get()
  @OwnedList("exploitant", "id_exploitant")
  findAll() {
    return this.fournisseurService.findAll();
  }

  @Get(":id")
  findOne(@Param("id", ParseIntPipe) id: number) {
    return this.fournisseurService.findOne(Number(id));
  }

  @Put(":id")
  @ApiBody({ type: UpdateFournisseurDto })
  update(@Param("id", ParseIntPipe) id: number, @Body() dto: UpdateFournisseurDto) {
    return this.fournisseurService.update(Number(id), dto);
  }

  @Delete(":id")
  remove(@Param("id", ParseIntPipe) id: number) {
    return this.fournisseurService.remove(Number(id));
  }
}
