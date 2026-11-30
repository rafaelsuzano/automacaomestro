# Achados conhecidos (exibidos em todo relatorio). Formato: - [critico|alerta|info] Titulo: descricao
- [critico] Senha em texto claro no log do Android: na build hml o OkHttp registra no logcat o corpo da requisição de login (usuário e senha). Confirmar que o interceptor de log está desligado em produção.
- [alerta] Home sem os cards de produtos (intermitente): GET /applications retorna 200 com dados, mas a lista não é desenhada. Os fluxos registram DEFEITO_home_sem_cards.png e reabrem o app uma vez.
- [alerta] Login sem resposta do servidor (hml): o POST de autenticação às vezes não responde e o botão fica em loading sem timeout nem mensagem. Tempo limite dos testes: 90s.
- [info] Campos obrigatórios sem mensagem: o app não exibe texto de obrigatoriedade; a regra é aplicada desabilitando o botão Próximo.
