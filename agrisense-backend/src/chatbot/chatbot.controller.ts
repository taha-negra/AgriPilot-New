import {
  Body,
  Controller,
  Delete,
  Get,
  Param,
  ParseIntPipe,
  Post,
  Put,
  Query,
} from "@nestjs/common";
import { ApiBody, ApiTags } from "@nestjs/swagger";
import { CreateChatbotDto } from "./dto/create-chatbot.dto";
import { UpdateChatbotDto } from "./dto/update-chatbot.dto";
import { ChatbotService } from "./chatbot.service";

@ApiTags("chatbot")
@Controller("chatbot")
export class ChatbotController {
  constructor(private readonly chatbotService: ChatbotService) {}

  @Post()
  @ApiBody({ type: CreateChatbotDto })
  create(@Body() dto: CreateChatbotDto) {
    return this.chatbotService.create(dto);
  }

  @Get()
  findAll() {
    return this.chatbotService.findAll();
  }

  @Get("exploitant/:idExploitant/conversations")
  findConversations(@Param("idExploitant") idExploitant: string) {
    return this.chatbotService.findConversations(Number(idExploitant));
  }

  @Get("conversations/:conversationId")
  findConversationMessages(
    @Param("conversationId") conversationId: string,
    @Query("idExploitant") idExploitant?: string,
  ) {
    return this.chatbotService.findConversationMessages(
      conversationId,
      idExploitant ? Number(idExploitant) : undefined,
    );
  }

  @Get("context/parcelle/:idParcelle")
  contextParcelle(@Param("idParcelle") idParcelle: string) {
    return this.chatbotService.contextParcelle(Number(idParcelle));
  }

  @Get("context/economique/:idParcelle")
  contextEconomique(@Param("idParcelle") idParcelle: string) {
    return this.chatbotService.contextEconomique(Number(idParcelle));
  }

  @Get("exploitant/:idExploitant")
  findByExploitant(@Param("idExploitant") idExploitant: string) {
    return this.chatbotService.findByExploitant(Number(idExploitant));
  }

  @Get(":id")
  findOne(@Param("id", ParseIntPipe) id: number) {
    return this.chatbotService.findOne(Number(id));
  }

  @Put(":id")
  @ApiBody({ type: UpdateChatbotDto })
  update(@Param("id", ParseIntPipe) id: number, @Body() dto: UpdateChatbotDto) {
    return this.chatbotService.update(Number(id), dto);
  }

  @Delete(":id")
  remove(@Param("id", ParseIntPipe) id: number) {
    return this.chatbotService.remove(Number(id));
  }
}
