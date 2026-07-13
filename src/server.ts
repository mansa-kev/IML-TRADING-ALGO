import express from 'express';
import path from 'path';
import { fileURLToPath } from 'url';
import dotenv from 'dotenv';
import { GoogleGenAI, Type } from '@google/genai';

// Load environment variables
dotenv.config();

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

const app = express();
app.use(express.json({ limit: '10mb' }));

// Lazy initialization of Gemini client
let aiClient: GoogleGenAI | null = null;

function getGeminiClient(): GoogleGenAI {
  if (!aiClient) {
    const apiKey = process.env.GEMINI_API_KEY;
    if (!apiKey) {
      throw new Error('GEMINI_API_KEY is not defined. Please configure your API key in AI Studio under Settings > Secrets.');
    }
    aiClient = new GoogleGenAI({
      apiKey,
      httpOptions: {
        headers: {
          'User-Agent': 'aistudio-build',
        },
      },
    });
  }
  return aiClient;
}

// Health/Status check
app.get('/api/status', (req, res) => {
  const hasKey = !!process.env.GEMINI_API_KEY;
  res.json({
    status: 'online',
    hasApiKey: hasKey,
    environment: process.env.NODE_ENV || 'development'
  });
});

// 1. General Chat Endpoint
app.post('/api/chat', async (req, res) => {
  try {
    const { messages, systemInstruction } = req.body;
    
    if (!messages || !Array.isArray(messages)) {
      return res.status(400).json({ error: 'Invalid messages array provided.' });
    }

    const ai = getGeminiClient();
    
    // Format messages for @google/genai
    // The format is an array of content objects: { role: 'user'|'model', parts: [{ text: '...' }] }
    const contents = messages.map((msg: any) => ({
      role: msg.role === 'assistant' ? 'model' : 'user',
      parts: [{ text: msg.content }],
    }));

    const response = await ai.models.generateContent({
      model: 'gemini-3.5-flash',
      contents,
      config: {
        systemInstruction: systemInstruction || 'You are a helpful, professional, and inspiring creative AI assistant.',
        temperature: 0.7,
      },
    });

    res.json({
      content: response.text || '',
    });
  } catch (error: any) {
    console.error('Error in /api/chat:', error);
    res.status(500).json({ error: error.message || 'An error occurred while generating content.' });
  }
});

// 2. Specialized Code Generation Endpoint (Structured JSON)
app.post('/api/generate-code', async (req, res) => {
  try {
    const { prompt, context } = req.body;
    if (!prompt) {
      return res.status(400).json({ error: 'Prompt is required.' });
    }

    const ai = getGeminiClient();
    
    const systemInstruction = `You are an expert full-stack frontend engineer.
Your task is to generate complete, modern, and beautiful single-page component code consisting of HTML, CSS, and JS.
The code should be highly interactive, fully styled using Tailwind CSS or standard modern CSS, and include a complete layout with animations.
You must return your response in a structured JSON format with three fields:
- html: The complete HTML markup (excluding wrapping <html>, <head>, or <body> tags, but including any interactive components).
- css: Any custom CSS styling needed beyond standard Tailwind classes.
- js: Modern JavaScript for interactivity (do not wrap in <script> tags). This script will execute within the iframe scope and can query/interact with the generated HTML. Include full event listeners, state updates, and dynamic effects.

Make sure the output is incredibly interactive, functional, and gorgeous! Avoid simple placeholders. Build fully realized small web utilities, visualizations, trackers, or games.`;

    const response = await ai.models.generateContent({
      model: 'gemini-3.5-flash',
      contents: context 
        ? `Context of previous work: ${context}\n\nNew request: ${prompt}`
        : prompt,
      config: {
        systemInstruction,
        temperature: 0.4,
        responseMimeType: 'application/json',
        responseSchema: {
          type: Type.OBJECT,
          properties: {
            html: {
              type: Type.STRING,
              description: 'The body HTML of the component. Use modern components and beautiful typography.',
            },
            css: {
              type: Type.STRING,
              description: 'Additional custom CSS stylesheets or animation keyframes if needed.',
            },
            js: {
              type: Type.STRING,
              description: 'The JavaScript code for behavior, click actions, dynamic updates, or animations.',
            },
          },
          required: ['html', 'css', 'js'],
        },
      },
    });

    const result = JSON.parse(response.text || '{}');
    res.json(result);
  } catch (error: any) {
    console.error('Error in /api/generate-code:', error);
    res.status(500).json({ error: error.message || 'An error occurred while generating code.' });
  }
});

// 3. Specialized SVG Designer Endpoint (Structured JSON)
app.post('/api/generate-svg', async (req, res) => {
  try {
    const { prompt, style } = req.body;
    if (!prompt) {
      return res.status(400).json({ error: 'Prompt is required.' });
    }

    const ai = getGeminiClient();

    const systemInstruction = `You are a talented senior graphic designer and master of vector illustration.
Your goal is to generate a beautiful, raw, responsive SVG graphic according to the user's prompt.
The SVG MUST meet these strict standards:
- It must have proper viewBox and width/height attributes (default to width="100%" height="100%").
- It must be self-contained, using modern vector primitives, gradients, paths, clips, and clean grouping.
- It must be fully responsive, scaling beautifully on any container size.
- Use elegant, vibrant palettes matching the selected style: '${style || 'modern-flat'}'. Styles available: modern-flat, neon-cyberpunk, organic-minimalist, isometric, abstract-geometric.
- Return the raw SVG code within a structured JSON object. Do not include any markdown wrapper or backticks.`;

    const response = await ai.models.generateContent({
      model: 'gemini-3.5-flash',
      contents: `Generate a gorgeous SVG illustrating: "${prompt}" with '${style || 'modern-flat'}' style.`,
      config: {
        systemInstruction,
        temperature: 0.5,
        responseMimeType: 'application/json',
        responseSchema: {
          type: Type.OBJECT,
          properties: {
            svgCode: {
              type: Type.STRING,
              description: 'The complete, raw <svg>...</svg> XML string. Must be fully valid SVG, including opening and closing tags, styles, gradients, and paths.',
            },
            explanation: {
              type: Type.STRING,
              description: 'A brief 1-2 sentence description of the artistic and layout decisions made for this vector graphic.',
            },
          },
          required: ['svgCode', 'explanation'],
        },
      },
    });

    const result = JSON.parse(response.text || '{}');
    res.json(result);
  } catch (error: any) {
    console.error('Error in /api/generate-svg:', error);
    res.status(500).json({ error: error.message || 'An error occurred while generating SVG.' });
  }
});

// 4. Document Composer Endpoint (Structured JSON)
app.post('/api/generate-document', async (req, res) => {
  try {
    const { topic, format, length } = req.body;
    if (!topic) {
      return res.status(400).json({ error: 'Topic is required.' });
    }

    const ai = getGeminiClient();

    const systemInstruction = `You are an expert content creator, copywriter, and technical author.
Your task is to write a highly detailed, professional document on the user's topic.
The document must be well-structured with sections, subtitles, bullet points, and highly engaging paragraphs.
Format: ${format || 'article'} (Options: article, report, guide, speech, proposal).
Length: ${length || 'medium'} (Options: short, medium, long).

You must return a JSON payload with the following fields:
- title: The title of the document.
- summary: A brief 2-sentence executive summary.
- sections: An array of section objects, each containing:
  - heading: The section heading.
  - content: Detailed section content (written in rich Markdown format, including subheadings, lists, bold text, or blockquotes).`;

    const response = await ai.models.generateContent({
      model: 'gemini-3.5-flash',
      contents: `Create a professional ${length || 'medium'} ${format || 'article'} on the topic: "${topic}"`,
      config: {
        systemInstruction,
        temperature: 0.6,
        responseMimeType: 'application/json',
        responseSchema: {
          type: Type.OBJECT,
          properties: {
            title: { type: Type.STRING },
            summary: { type: Type.STRING },
            sections: {
              type: Type.ARRAY,
              items: {
                type: Type.OBJECT,
                properties: {
                  heading: { type: Type.STRING },
                  content: { type: Type.STRING, description: 'Rich paragraph content written in markdown format.' },
                },
                required: ['heading', 'content'],
              },
            },
          },
          required: ['title', 'summary', 'sections'],
        },
      },
    });

    const result = JSON.parse(response.text || '{}');
    res.json(result);
  } catch (error: any) {
    console.error('Error in /api/generate-document:', error);
    res.status(500).json({ error: error.message || 'An error occurred while generating the document.' });
  }
});

// Serve static assets in production
if (process.env.NODE_ENV === 'production') {
  // Static middleware to serve the bundled SPA
  app.use(express.static(path.join(__dirname, '../dist')));
  
  // Wildcard handler to route to index.html for SPA client-side routing
  app.get('*', (req, res, next) => {
    if (req.path.startsWith('/api')) {
      return next();
    }
    res.sendFile(path.join(__dirname, '../dist/index.html'));
  });
}

// Listen on environment port or fallback
const PORT = process.env.PORT || 3001;
app.listen(PORT, () => {
  console.log(`Backend server listening on port ${PORT} in ${process.env.NODE_ENV || 'development'} mode.`);
});
