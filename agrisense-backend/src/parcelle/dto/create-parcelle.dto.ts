import { ApiProperty } from "@nestjs/swagger";
import {
  IsInt,
  IsNotEmpty,
  IsNumber,
  IsObject,
  IsOptional,
  IsPositive,
  IsString,
  MaxLength,
} from "class-validator";

export class CreateParcelleDto {
  @ApiProperty({ example: 1 })
  @IsInt()
  @IsPositive()
  id_exploitation: number;

  @ApiProperty({ example: "Parcelle Nord" })
  @IsString()
  @IsNotEmpty({ message: "Le nom de la parcelle est obligatoire." })
  @MaxLength(150)
  nom_parcelle: string;

  @ApiProperty({ example: 6.75, required: false, nullable: true })
  @IsOptional()
  @IsNumber({ allowNaN: false, allowInfinity: false })
  @IsPositive({ message: "La superficie doit etre strictement positive." })
  superficie_parcelle?: number | null;

  @ApiProperty({ example: "limono-argileux", required: false, nullable: true })
  @IsOptional()
  @IsString()
  @MaxLength(100)
  type_sol?: string | null;

  @ApiProperty({ example: "goutte-a-goutte", required: false, nullable: true })
  @IsOptional()
  @IsString()
  @MaxLength(100)
  methode_irrigation?: string | null;

  @ApiProperty({
    example: {
      type: "Polygon",
      coordinates: [
        [
          [-9.598, 30.428],
          [-9.597, 30.428],
          [-9.597, 30.429],
          [-9.598, 30.429],
          [-9.598, 30.428],
        ],
      ],
    },
    required: false,
    nullable: true,
  })
  @IsOptional()
  @IsObject()
  coordonnees_polygone?: Record<string, any> | null;
}
