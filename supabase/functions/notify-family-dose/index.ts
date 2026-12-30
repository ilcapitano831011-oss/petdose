// Supabase Edge Function: notify-family-dose
// 가족 구성원 중 한 명이 투약을 완료하면 같은 가족의 다른 기기(FCM)로 즉시 푸시 알림을 발송합니다.
// 배포: supabase functions deploy notify-family-dose
// 환경변수: SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY, FCM_SERVER_KEY

import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

interface NotifyPayload {
  family_id: string;
  dose_log_id: string;
  medication_id: string;
  logged_by_nickname: string;
  injection_site?: string | null;
}

Deno.serve(async (req: Request) => {
  if (req.method !== 'POST') {
    return new Response('Method Not Allowed', { status: 405 });
  }

  try {
    const body = (await req.json()) as NotifyPayload;
    const supabaseUrl = Deno.env.get('SUPABASE_URL') ?? '';
    const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '';
    const fcmServerKey = Deno.env.get('FCM_SERVER_KEY') ?? '';

    if (!supabaseUrl || !serviceRoleKey) {
      return Response.json({ skipped: true, reason: 'missing_supabase_env' });
    }

    const supabase = createClient(supabaseUrl, serviceRoleKey);

    // 1. 약품 및 반려동물 이름 조회
    const { data: medRow } = await supabase
      .from('medications')
      .select('name, pets(name)')
      .eq('id', body.medication_id)
      .single();

    const medName = (medRow?.name as string | undefined) ?? '정기 투약';
    const petName =
      ((medRow?.pets as { name?: string } | null)?.name) ?? '반려동물';
    const sitePart = body.injection_site ? ` (${body.injection_site})` : '';

    // 2. 같은 가족 기기의 푸시 토큰 조회
    const { data: tokens } = await supabase
      .from('device_push_tokens')
      .select('push_token')
      .eq('family_id', body.family_id);

    const tokenList = (tokens ?? []).map((t) => t.push_token as string);
    if (!fcmServerKey || tokenList.length === 0) {
      return Response.json({
        sent: 0,
        message: 'No FCM key or registered family tokens',
      });
    }

    // 3. FCM 푸시 발송
    const title = `PetDose · ${petName} 투약 완료`;
    const messageBody = `${body.logged_by_nickname}님이 ${medName}${sitePart}을(를) 완료했어요. 중복 투약하지 않아도 돼요!`;

    const fcmRes = await fetch('https://fcm.googleapis.com/fcm/send', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `key=${fcmServerKey}`,
      },
      body: JSON.stringify({
        registration_ids: tokenList,
        notification: {
          title,
          body: messageBody,
        },
        data: {
          dose_log_id: body.dose_log_id,
          medication_id: body.medication_id,
        },
      }),
    });

    return Response.json({
      sent: tokenList.length,
      fcmStatus: fcmRes.status,
    });
  } catch (error) {
    return Response.json(
      { error: String(error) },
      { status: 500 },
    );
  }
});
