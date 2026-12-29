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
import { CreateClientDto } from "./dto/create-client.dto";
import { UpdateClientDto } from "./dto/update-client.dto";
import { ClientService } from "./client.service";

@ApiTags("clients")
@Controller("clients")
@OwnedParams({ id: "client" })
export class ClientController {
  constructor(private readonly clientService: ClientService) {}

  @Post()
  @RequireOwned("body", "id_exploitant")
  @ApiBody({ type: CreateClientDto })
  create(@Body() dto: CreateClientDto) {
    return this.clientService.create(dto);
  }

  @Get()
  @OwnedList("exploitant", "id_exploitant")
  findAll() {
    return this.clientService.findAll();
  }

  @Get(":id")
  findOne(@Param("id", ParseIntPipe) id: number) {
    return this.clientService.findOne(Number(id));
  }

  @Put(":id")
  @ApiBody({ type: UpdateClientDto })
  update(@Param("id", ParseIntPipe) id: number, @Body() dto: UpdateClientDto) {
    return this.clientService.update(Number(id), dto);
  }

  @Delete(":id")
  remove(@Param("id", ParseIntPipe) id: number) {
    return this.clientService.remove(Number(id));
  }
}
