import { ApiProperty } from "@nestjs/swagger";

export class CreateOperationEquipementDto {
  @ApiProperty({ example: 1 })
  id_operation: number;

  @ApiProperty({ example: 1 })
  id_em: number;
}
