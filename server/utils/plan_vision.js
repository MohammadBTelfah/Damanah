// utils/plan_vision.js
// Reads a floor-plan IMAGE with an OpenAI vision model and returns raw take-off data.
// The output keys stay compatible with the Flutter app; utils/planAnalysis.js
// normalizes them for the BOQ engine.
const OpenAI = require("openai");

// Model is configurable; gpt-4o reads dimension strings far more reliably than gpt-4o-mini.
const VISION_MODEL = process.env.OPENAI_VISION_MODEL || "gpt-4o";

let client = null;
function getClient() {
  if (!client) client = new OpenAI({ apiKey: process.env.OPENAI_API_KEY });
  return client;
}

const PROMPT = `
You are a senior quantity surveyor doing a take-off from ONE architectural floor plan (typical floor).
Work only from what is drawn and written on the plan. Never invent values: use null when unknown.

Method:
1. Read every written dimension (e.g. 4.20, 6.00, 420, 4.20x6.00). Detect the unit (m or cm) and convert to metres.
2. Rooms: list every space with its name as written and its area (written area, or length x width from dimensions).
   type = "wet" for bathrooms, WC, kitchens, laundry; otherwise "dry".
3. totalArea: the gross floor area INCLUDING walls. If a total (e.g. "314.80 m2") is written, use it.
   Otherwise compute it from the overall outer dimensions.
4. externalPerimeter: length of the outer outline of the building in metres (from overall dimensions).
5. wallPerimeterLinear: total length of ALL wall centre-lines, external + internal, in metres.
6. Windows: count every window symbol; estimatedTotalArea = sum of (width x height) in m²,
   using the written window widths and height 1.5 m when the height is not written.
7. Doors: count internal doors (door swings inside the unit) and entrance doors separately.
8. Voids / light wells / shafts marked OPEN, VOID, منور: count, total area and their perimeter.
9. ceilingHeightDefault: only if written on the plan (section note), otherwise null.
10. Self-check: the sum of room areas should be 80–92% of totalArea (walls take the rest).
    If not, re-read the dimensions; put any doubt in notes and lower confidence.

Return ONLY this JSON object:
{
  "totalArea": number|null,
  "externalPerimeter": number|null,
  "wallPerimeterLinear": number|null,
  "ceilingHeightDefault": number|null,
  "rooms": [{ "name": string, "area": number|null, "type": "wet"|"dry" }],
  "bathrooms": number|null,
  "kitchens": number|null,
  "openings": {
    "windows": { "count": number|null, "estimatedTotalArea": number|null },
    "internalDoors": { "count": number|null },
    "entranceDoors": { "count": number|null },
    "voids": { "count": number, "totalVoidArea": number, "voidPerimeter": number }
  },
  "structuralElements": { "columnsCount": number|null, "hasStaircase": boolean },
  "confidence": number,   // 0..1
  "notes": string[]
}
`;

async function analyzeFloorPlanImage(imageUrl) {
  try {
    const response = await getClient().chat.completions.create({
      model: VISION_MODEL,
      temperature: 0,
      messages: [
        {
          role: "user",
          content: [
            { type: "text", text: PROMPT },
            { type: "image_url", image_url: { url: imageUrl, detail: "high" } },
          ],
        },
      ],
      response_format: { type: "json_object" },
      max_tokens: 2500,
    });

    return JSON.parse(response.choices[0].message.content);
  } catch (e) {
    console.error("Vision Analysis Error:", e);
    throw new Error("Failed to analyze plan image: " + e.message);
  }
}

module.exports = { analyzeFloorPlanImage, VISION_MODEL };
