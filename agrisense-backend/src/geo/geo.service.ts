import { Injectable, Logger } from "@nestjs/common";
import axios from "axios";

interface SearchOptions {
  latitude?: number;
  longitude?: number;
  limit?: number;
}

interface PlaceSearchResult {
  label: string;
  subtitle: string | null;
  latitude: number;
  longitude: number;
  type: string | null;
  source: string;
}

@Injectable()
export class GeoService {
  private readonly logger = new Logger(GeoService.name);
  private readonly searchCache = new Map<string, PlaceSearchResult[]>();

  async searchPlaces(query: string, options: SearchOptions = {}) {
    const cleanQuery = (query ?? "").trim();
    if (cleanQuery.length < 2) return [];

    const limit = this.clampLimit(options.limit);
    const cacheKey = [
      cleanQuery.toLocaleLowerCase("fr"),
      options.latitude?.toFixed(2) ?? "",
      options.longitude?.toFixed(2) ?? "",
      limit,
    ].join("|");

    const cached = this.searchCache.get(cacheKey);
    if (cached) return cached;

    const results = await this.searchWithFallbacks(cleanQuery, options, limit);

    this.searchCache.set(cacheKey, results);
    return results;
  }

  private async searchWithFallbacks(
    query: string,
    options: SearchOptions,
    limit: number,
  ) {
    for (const variant of this.queryVariants(query)) {
      const nominatimResults = await this.searchNominatim(
        variant,
        options,
        limit,
      );
      if (nominatimResults.length > 0) return nominatimResults;
    }

    for (const variant of this.queryVariants(query)) {
      const openMeteoResults = await this.searchOpenMeteo(variant, limit);
      if (openMeteoResults.length > 0) return openMeteoResults;
    }

    return [];
  }

  private async searchNominatim(
    query: string,
    options: SearchOptions,
    limit: number,
  ) {
    try {
      const viewbox = this.viewboxAround(options.latitude, options.longitude);
      const response = await axios.get(
        "https://nominatim.openstreetmap.org/search",
        {
          params: {
            format: "jsonv2",
            q: query,
            addressdetails: 1,
            limit,
            countrycodes: "ma",
            dedupe: 1,
            "accept-language": "fr",
            ...(viewbox ? { viewbox } : {}),
          },
          timeout: 6500,
          headers: {
            "User-Agent": "AgriPilot-PFE/1.0",
            "Accept-Language": "fr",
          },
        },
      );

      const rows = Array.isArray(response.data) ? response.data : [];
      return rows
        .map((row) => this.fromNominatim(row))
        .filter((row): row is PlaceSearchResult => row !== null)
        .sort((a, b) => this.score(b) - this.score(a))
        .slice(0, limit);
    } catch (error) {
      this.logger.warn(
        `Recherche Nominatim indisponible pour "${query}": ${
          error instanceof Error ? error.message : error
        }`,
      );
      return [];
    }
  }

  private async searchOpenMeteo(query: string, limit: number) {
    try {
      const response = await axios.get(
        "https://geocoding-api.open-meteo.com/v1/search",
        {
          params: {
            name: query,
            count: limit,
            language: "fr",
            format: "json",
          },
          timeout: 6500,
        },
      );

      const rows = Array.isArray(response.data?.results)
        ? response.data.results
        : [];
      return rows
        .map((row) => this.fromOpenMeteo(row))
        .filter((row): row is PlaceSearchResult => row !== null)
        .slice(0, limit);
    } catch (error) {
      this.logger.warn(
        `Recherche Open-Meteo geocoding indisponible pour "${query}": ${
          error instanceof Error ? error.message : error
        }`,
      );
      return [];
    }
  }

  private fromNominatim(row: any): PlaceSearchResult | null {
    const latitude = Number(row?.lat);
    const longitude = Number(row?.lon);
    if (!Number.isFinite(latitude) || !Number.isFinite(longitude)) return null;

    const address = row?.address ?? {};
    const label = this.cleanText(
      row?.name ??
        address.farm ??
        address.village ??
        address.town ??
        address.city ??
        address.hamlet ??
        this.firstDisplayPart(row?.display_name),
    );
    if (!label) return null;

    const subtitleParts = [
      address.suburb,
      address.village,
      address.town,
      address.city,
      address.county,
      address.state,
    ]
      .map((part) => this.cleanText(part))
      .filter((part, index, all): part is string => {
        if (!part || part === label) return false;
        return all.indexOf(part) === index;
      })
      .slice(0, 3);

    return {
      label,
      subtitle: subtitleParts.length > 0 ? subtitleParts.join(", ") : null,
      latitude,
      longitude,
      type: this.cleanText(row?.type ?? row?.class),
      source: "Nominatim",
    };
  }

  private fromOpenMeteo(row: any): PlaceSearchResult | null {
    const latitude = Number(row?.latitude);
    const longitude = Number(row?.longitude);
    const label = this.cleanText(row?.name);
    if (!label || !Number.isFinite(latitude) || !Number.isFinite(longitude)) {
      return null;
    }

    const subtitleParts = [row?.admin2, row?.admin1, row?.country]
      .map((part) => this.cleanText(part))
      .filter((part, index, all): part is string => {
        if (!part || part === label) return false;
        return all.indexOf(part) === index;
      })
      .slice(0, 3);

    return {
      label,
      subtitle: subtitleParts.length > 0 ? subtitleParts.join(", ") : null,
      latitude,
      longitude,
      type: "lieu",
      source: "Open-Meteo",
    };
  }

  private viewboxAround(latitude?: number, longitude?: number) {
    if (!Number.isFinite(latitude) || !Number.isFinite(longitude)) return null;
    const lat = Number(latitude);
    const lon = Number(longitude);
    const delta = 1.2;
    return [
      (lon - delta).toFixed(4),
      (lat + delta).toFixed(4),
      (lon + delta).toFixed(4),
      (lat - delta).toFixed(4),
    ].join(",");
  }

  private clampLimit(value?: number) {
    if (!Number.isFinite(value)) return 8;
    return Math.max(3, Math.min(10, Math.trunc(Number(value))));
  }

  private firstDisplayPart(value: unknown) {
    if (typeof value !== "string") return null;
    return value.split(",")[0]?.trim() ?? null;
  }

  private cleanText(value: unknown) {
    if (typeof value !== "string") return null;
    const cleaned = value.replace(/\s+/g, " ").trim();
    return cleaned || null;
  }

  private queryVariants(query: string) {
    const normalized = query.replace(/\s+/g, " ").trim();
    const variants = new Set<string>([normalized]);
    const lower = normalized.toLocaleLowerCase("fr");

    if (/\bmou\b/.test(lower)) {
      variants.add(normalized.replace(/\bmou\b/gi, "Moul"));
    }
    if (/\bmoul\b/.test(lower)) {
      variants.add(normalized.replace(/\bmoul\b/gi, "Mou"));
    }
    if (/\bal\b/.test(lower)) {
      variants.add(normalized.replace(/\bal\b/gi, "El"));
    }
    if (/\bel\b/.test(lower)) {
      variants.add(normalized.replace(/\bel\b/gi, "Al"));
    }

    return [...variants].slice(0, 5);
  }

  private score(result: PlaceSearchResult) {
    let value = 0;
    if (result.subtitle) value += 1;
    if (result.type === "farm" || result.type === "village") value += 1;
    return value;
  }
}
