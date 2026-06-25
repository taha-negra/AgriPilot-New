import { ApiProperty } from "@nestjs/swagger";
import {
  IsNotEmpty,
  IsNumber,
  IsOptional,
  IsPositive,
  IsString,
  MaxLength,
} from "class-validator";

export class CreateLotRecolteDto {
  @ApiProperty({ example: 1 })
  @IsNumber()
  @IsPositive()
  id_recolte: number;

  @ApiProperty({ example: 1 })
  @IsNumber()
  @IsPositive()
  id_parcelle: number;

  @ApiProperty({ example: "TOM-2026-001" })
  @IsString()
  @IsNotEmpty()
  @MaxLength(30)
  numero_lot: string;

  @ApiProperty({ example: 5000 })
  @IsNumber()
  @IsPositive()
  quantite_initiale: number;

  @ApiProperty({ example: "kg" })
  @IsString()
  @IsNotEmpty()
  @MaxLength(40)
  unite: string;

  @ApiProperty({ example: "standard", required: false, nullable: true })
  @IsOptional()
  @IsString()
  @MaxLength(40)
  qualite?: string | null;

  @ApiProperty({ example: "Hangar A", required: false, nullable: true })
  @IsOptional()
  @IsString()
  @MaxLength(150)
  emplacement_stockage?: string | null;

  @ApiProperty({ example: "Remarque lot", required: false, nullable: true })
  @IsOptional()
  @IsString()
  @MaxLength(500)
  remarque?: string | null;
}
