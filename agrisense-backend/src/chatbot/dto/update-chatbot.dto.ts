import { ApiProperty } from "@nestjs/swagger";

export class UpdateChatbotDto {
  @ApiProperty({ example: 1, required: false })
  id_exploitant?: number;

  @ApiProperty({
    example: "2026-05-06T10:00:00Z",
    required: false,
    nullable: true,
  })
  date_interaction?: string | null;

  @ApiProperty({
    example: "Quel est le coût total de ma parcelle nord ?",
    required: false,
    nullable: true,
  })
  question_utilisateur?: string | null;

  @ApiProperty({
    example: "conv-20260607-abc123",
    required: false,
    nullable: true,
  })
  conversation_id?: string | null;

  @ApiProperty({
    example: "Taches de la semaine",
    required: false,
    nullable: true,
  })
  conversation_title?: string | null;

  @ApiProperty({
    example:
      "Le coût total actuel est calculé à partir des opérations enregistrées.",
    required: false,
    nullable: true,
  })
  reponse_chatbot?: string | null;

  @ApiProperty({
    example: "Utilisateur: question sur les coûts; Bot: réponse synthétique.",
    required: false,
    nullable: true,
  })
  historique_interaction?: string | null;
}
