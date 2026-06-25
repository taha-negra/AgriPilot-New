import { Controller, Get, Query } from "@nestjs/common";
import { ApiTags } from "@nestjs/swagger";
import { GeoService } from "./geo.service";

@ApiTags("geo")
@Controller("geo")
export class GeoController {
  constructor(private readonly geoService: GeoService) {}

  @Get("search")
  search(
    @Query("q") query: string,
    @Query("lat") latitude?: string,
    @Query("lon") longitude?: string,
    @Query("limit") limit?: string,
  ) {
    return this.geoService.searchPlaces(query, {
      latitude: this.toOptionalNumber(latitude),
      longitude: this.toOptionalNumber(longitude),
      limit: this.toOptionalNumber(limit),
    });
  }

  private toOptionalNumber(value?: string) {
    if (value === undefined || value === null || value.trim() === "") {
      return undefined;
    }
    const parsed = Number(value);
    return Number.isFinite(parsed) ? parsed : undefined;
  }
}
