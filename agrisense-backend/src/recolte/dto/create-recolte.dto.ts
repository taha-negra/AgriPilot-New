import { ApiProperty } from "@nestjs/swagger";
import {
  IsDateString,
  IsNotEmpty,
  IsNumber,
  IsOptional,
  IsPositive,
  IsString,
  MaxLength,
  MinLength,
} from "class-validator";

export class CreateRecolteDto {
  @ApiProperty({ example: 1 })
  @IsNumber()
  @IsPositive()
  id_parcelle: number;

  @ApiProperty({ example: 5000 })
  @IsNumber()
  @IsPositive()
  quantite_recoltee: number;

  @ApiProperty({ example: "kg" })
  @IsString()
  @IsNotEmpty()
  @MaxLength(40)
  unite_recolte: string;

  @ApiProperty({ example: "2026-05-25", required: false })
  @IsOptional()
  @IsDateString()
  date_recolte?: string;

  @ApiProperty({ example: "manuelle", required: false, nullable: true })
  @IsOptional()
  @IsString()
  @MaxLength(40)
  mode_recolte?: string | null;

  @ApiProperty({ example: "standard", required: false, nullable: true })
  @IsOptional()
  @IsString()
  @MaxLength(40)
  qualite?: string | null;

  @ApiProperty({ example: "Bonne maturite", required: false, nullable: true })
  @IsOptional()
  @IsString()
  @MaxLength(500)
  remarque?: string | null;
}
