// LearnLynk Technical Test - Section 3: Edge Function
// POST /create-task endpoint with validation and Realtime broadcast

import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.39.0";

// CORS headers for browser requests
const corsHeaders = {
    "Access-Control-Allow-Origin": "*",
    "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

// Valid task types
const VALID_TASK_TYPES = ["call", "email", "review"] as const;
type TaskType = typeof VALID_TASK_TYPES[number];

// Request body interface
interface CreateTaskRequest {
    application_id: string;
    task_type: TaskType;
    due_at: string;
    title?: string;
    description?: string;
}

// Response interface
interface CreateTaskResponse {
    success: boolean;
    task_id?: string;
    error?: string;
}

// Validation function
function validateRequest(body: any): { valid: boolean; error?: string } {
    // Check required fields
    if (!body.application_id) {
        return { valid: false, error: "Missing required field: application_id" };
    }

    if (!body.task_type) {
        return { valid: false, error: "Missing required field: task_type" };
    }

    if (!body.due_at) {
        return { valid: false, error: "Missing required field: due_at" };
    }

    // Validate task_type
    if (!VALID_TASK_TYPES.includes(body.task_type)) {
        return {
            valid: false,
            error: `Invalid task_type. Must be one of: ${VALID_TASK_TYPES.join(", ")}`,
        };
    }

    // Validate due_at is a valid date and in the future
    const dueDate = new Date(body.due_at);
    if (isNaN(dueDate.getTime())) {
        return { valid: false, error: "Invalid due_at format. Must be a valid ISO 8601 date string" };
    }

    const now = new Date();
    if (dueDate <= now) {
        return { valid: false, error: "due_at must be in the future" };
    }

    return { valid: true };
}

serve(async (req: Request) => {
    // Handle CORS preflight requests
    if (req.method === "OPTIONS") {
        return new Response("ok", { headers: corsHeaders });
    }

    try {
        // Only accept POST requests
        if (req.method !== "POST") {
            return new Response(
                JSON.stringify({ success: false, error: "Method not allowed" }),
                {
                    status: 405,
                    headers: { ...corsHeaders, "Content-Type": "application/json" },
                }
            );
        }

        // Parse request body
        let body: CreateTaskRequest;
        try {
            body = await req.json();
        } catch (error) {
            return new Response(
                JSON.stringify({ success: false, error: "Invalid JSON body" }),
                {
                    status: 400,
                    headers: { ...corsHeaders, "Content-Type": "application/json" },
                }
            );
        }

        // Validate request
        const validation = validateRequest(body);
        if (!validation.valid) {
            return new Response(
                JSON.stringify({ success: false, error: validation.error }),
                {
                    status: 400,
                    headers: { ...corsHeaders, "Content-Type": "application/json" },
                }
            );
        }

        // Initialize Supabase client with service role
        const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
        const supabaseServiceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;

        const supabase = createClient(supabaseUrl, supabaseServiceKey);

        // Verify application exists
        const { data: application, error: appError } = await supabase
            .from("applications")
            .select("id, tenant_id")
            .eq("id", body.application_id)
            .single();

        if (appError || !application) {
            return new Response(
                JSON.stringify({ success: false, error: "Application not found" }),
                {
                    status: 404,
                    headers: { ...corsHeaders, "Content-Type": "application/json" },
                }
            );
        }

        // Insert task into database
        const { data: task, error: insertError } = await supabase
            .from("tasks")
            .insert({
                related_id: body.application_id,
                type: body.task_type,
                title: body.title || `${body.task_type.charAt(0).toUpperCase() + body.task_type.slice(1)} task`,
                description: body.description || "",
                due_at: body.due_at,
                tenant_id: application.tenant_id,
                status: "pending",
            })
            .select("id")
            .single();

        if (insertError) {
            console.error("Error inserting task:", insertError);
            return new Response(
                JSON.stringify({ success: false, error: "Failed to create task" }),
                {
                    status: 500,
                    headers: { ...corsHeaders, "Content-Type": "application/json" },
                }
            );
        }

        // Emit Realtime broadcast event
        const channel = supabase.channel("tasks");
        await channel.send({
            type: "broadcast",
            event: "task.created",
            payload: {
                task_id: task.id,
                application_id: body.application_id,
                task_type: body.task_type,
                due_at: body.due_at,
                created_at: new Date().toISOString(),
            },
        });

        // Return success response
        const response: CreateTaskResponse = {
            success: true,
            task_id: task.id,
        };

        return new Response(JSON.stringify(response), {
            status: 200,
            headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
    } catch (error) {
        console.error("Unexpected error:", error);
        return new Response(
            JSON.stringify({
                success: false,
                error: "Internal server error",
            }),
            {
                status: 500,
                headers: { ...corsHeaders, "Content-Type": "application/json" },
            }
        );
    }
});
