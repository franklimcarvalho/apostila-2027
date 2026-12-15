# Login único sem 2 aparelhos (requer servidor)
HTML sozinho NÃO consegue derrubar outro aparelho. Para valer de verdade:
1) Crie projeto Supabase/Firebase ou servidor próprio com HTTPS.
2) Tabela sessions(user_id, token, device_id, last_seen). Ao logar, apague sessões antigas do usuário e grave a nova.
3) App envia token a cada 60s; se token não for o atual, mostra 'Sua conta foi conectada em outro aparelho' e desloga.
4) Sessão expira com last_seen > 30 min. Admin cria/troca/bloqueia senha no painel do servidor (senha com hash, nunca texto puro).
Veja schema.sql.
