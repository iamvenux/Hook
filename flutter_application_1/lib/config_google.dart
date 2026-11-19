/// Chave do Google usada pela BUSCA de endereços (Places).
///
/// É a mesma chave do mapa, que fica no AndroidManifest.xml. Se você
/// trocar a chave, troque nos dois lugares.
///
/// Importante: chamadas de busca (Places) saem como requisição HTTP
/// comum, sem a assinatura do app. Então a chave NÃO pode estar com a
/// restrição "Apps Android" no Google Cloud, ou a busca é recusada.
/// Deixe a restrição de aplicativo em "Nenhuma" e restrinja só as APIs
/// (Maps SDK for Android + Places API), ou crie uma segunda chave só
/// para a busca e coloque ela aqui.
const String chaveGoogle = 'AIzaSyB_sdStbMN4wCg7LkLKDhAvRBJPrEMHuIk';
