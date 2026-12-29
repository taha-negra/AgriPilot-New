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
  CurrentUserId,
  OwnedList,
  OwnedParams,
  RequireOwned,
  SelfScoped,
} from "../common/auth/access.decorators";
import type { AuthenticatedRequest } from "../common/auth/jwt-auth.guard";
import { AllowedInDemo, HiddenInDemo, IsDemo } from "../common/auth/read-only";
import { Limited, visitorAddress } from "../common/limits/limits";
import { CreateChatbotDto } from "./dto/create-chatbot.dto";
import { UpdateChatbotDto } from "./dto/update-chatbot.dto";
import { ChatbotService } from "./chatbot.service";

const TOO_MANY_QUESTIONS =
  "Vous avez posé beaucoup de questions aujourd’hui. L’assistant vous répondra de nouveau demain.";

// Un compte de demonstration est partage : les questions d'un visiteur ne sont
// pas montrees aux autres.
@ApiTags("chatbot")
@Controller("chatbot")
@OwnedParams({ id: "interactionChatbot" })
export class ChatbotController {
  constructor(private readonly chatbotService: ChatbotService) {}

  @Post()
  @RequireOwned("body", "id_exploitant")
  @AllowedInDemo()
  @Limited(
    {
      max: 15,
      minutes: 24 * 60,
      key: (request) =>
        `${visitorAddress(request)} ${(request as AuthenticatedRequest).user.id}`,
      except: "failure",
      message: TOO_MANY_QUESTIONS,
    },
    {
      max: 40,
      minutes: 24 * 60,
      key: visitorAddress,
      except: "failure",
      message: TOO_MANY_QUESTIONS,
    },
  )
  @ApiBody({ type: CreateChatbotDto })
  create(@Body() dto: CreateChatbotDto) {
    return this.chatbotService.create(dto);
  }

  @Get()
  @OwnedList("exploitant", "id_exploitant")
  findAll(@IsDemo() isDemo: boolean) {
    return isDemo ? [] : this.chatbotService.findAll();
  }

  @Get("exploitant/:idExploitant/conversations")
  findConversations(
    @Param("idExploitant") idExploitant: string,
    @IsDemo() isDemo: boolean,
  ) {
    return isDemo
      ? []
      : this.chatbotService.findConversations(Number(idExploitant));
  }

  @Get("conversations/:conversationId")
  @SelfScoped()
  findConversationMessages(
    @Param("conversationId") conversationId: string,
    @CurrentUserId() idExploitant: number,
  ) {
    return this.chatbotService.findConversationMessages(
      conversationId,
      idExploitant,
    );
  }

  @Delete("conversations/:conversationId")
  @SelfScoped()
  removeConversation(
    @Param("conversationId") conversationId: string,
    @CurrentUserId() idExploitant: number,
  ) {
    return this.chatbotService.removeConversation(conversationId, idExploitant);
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
  findByExploitant(
    @Param("idExploitant") idExploitant: string,
    @IsDemo() isDemo: boolean,
  ) {
    return isDemo
      ? []
      : this.chatbotService.findByExploitant(Number(idExploitant));
  }

  @Get(":id")
  @HiddenInDemo()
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
