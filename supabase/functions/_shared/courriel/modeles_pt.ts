// Les e-mails en portugais, ecrits a la main (portugais europeen, tournures
// neutres). Ils suivent le sens du francais (`modeles_fr.ts`) ; memes liens,
// memes boutons. Competence `mots-rewayah`.

import { APP } from './gabarit.ts'
import { GUIDE, type MotsGuide } from './outils.ts'
import { causeConversionRefusee, nomClasse, type MotsConversionRefusee } from './outils.ts'
import { avec, avisDans, bonjour, dateLongue, type Fabrique, type LangueEcrite, libre, type Parole, montantLisible,
  precisions, type Precisions, phraseChangementHeure, type MotsChangementHeure} from './outils.ts'
import { quandSeance, codeCandidat } from './modeles_fr.ts'
import { nomFormulaireDans } from './outils.ts'

/// C4 CANDIDATS (03/12/2026) : la ligne du guide de l'enseignant, dans cette langue.
export const GUIDE_PT: MotsGuide = {
  texte: 'Antes de continuar, leia o guia do professor: a remuneração, as horas, a espera por uma turma e as nossas regras. Abre-se na aplicação, depois de iniciar sessão.',
  libelle: 'Ler o guia do professor',
}

const PAROLE: Parole = {
  salut: 'Olá',
  fin: ',',
  salutSeul: 'Olá,',
  note: 'O detalhe encontra-se na aplicação, depois de iniciar sessão.',
  sujetLibre: 'Uma mensagem da Rewayah Academy',
  locale: 'pt-PT',
}
export const PRECISIONS_PT: Precisions = {
  locale: 'pt-PT',
  a: 'às',
  classe: (n) => `Turma: «${n}».`,
  eleves: (n, plusieurs) => plusieurs ? `Alunos: ${n}.` : `Aluno: ${n}.`,
  premiere: (q) => `Primeira sessão: ${q}.`,
}

const avis = avisDans(PAROLE)

const RAISON: Record<string, string> = {
  compte: 'Recebe este e-mail porque diz respeito à sua conta da Rewayah Academy.',
  inscription: 'Recebe este e-mail porque diz respeito a um pedido feito na Rewayah Academy.',
  classes: 'Recebe este e-mail porque diz respeito a uma turma que frequenta ou leciona.',
  facturation: 'Recebe este e-mail porque diz respeito à faturação do seu agregado familiar.',
  recrutement: 'Recebe este e-mail porque está em contacto com o nosso recrutamento.',
  direction: 'Recebe este e-mail da direção da Rewayah Academy.',
  nouvelles: 'Recebe este e-mail porque acompanha as novidades da Rewayah Academy.',
}

export const MOTS_CHANGEMENT_HEURE_PT: MotsChangementHeure = {
  locale: 'pt-PT',
  un: (date, jour, avant, apres, foyer) => `A partir de ${date}, ${foyer ? 'a aula da turma' : 'a sua aula'} de ${jour} passa das ${avant} para as ${apres}.`,
  plusieurs: (date, liste, foyer) => `A partir de ${date}, a hora ${foyer ? 'das aulas da turma' : 'das suas aulas'} muda: ${liste}.`,
  ligne: (jour, avant, apres) => `${jour}, das ${avant} às ${apres}`,
  unJour: (date, ja, avant, jb, apres, foyer) => `A partir de ${date}, ${foyer ? 'a aula da turma' : 'a sua aula'} passa de ${ja} às ${avant} para ${jb} às ${apres}.`,
  ligneJour: (ja, avant, jb, apres) => `de ${ja} às ${avant} para ${jb} às ${apres}`,
  mecque: 'A aula mantém a mesma hora em Meca: o que muda é a hora da sua cidade.',
  separateur: '; ',
}

/// Avis a la direction : une classe que la tache de nuit refuse de convertir
/// (HORLOGE-ET-LIEU, I5). Cause fermee, jamais le texte SQL ni un identifiant.
export const MOTS_CONVERSION_REFUSEE_PT: MotsConversionRefusee = {
  sujet: 'Uma turma não pôde passar para a hora de Meca',
  phrase: (classe, cause) => {
    const raison = { proche: 'uma mudança de hora está a menos de 28 dias', demi_heure: 'uma das suas faixas não tem hora certa em Meca', autre: 'uma verificação falhou, consulte a turma' }[cause]
    return classe ? `A turma ${classe} não pôde passar para a hora de Meca: ${raison}. Nenhum horário mudou; será tentada de novo esta noite.` : 'Uma turma não pôde passar para a hora de Meca. Nenhum horário mudou; será tentada de novo esta noite.'
  },
  bouton: 'Ver o horário',
}

const MODELES: Record<string, Fabrique> = {
  demande_recue: (d) => avis(d, 'Recebemos o seu pedido', 'Recebemos o seu pedido',
    'Recebemos o seu pedido de horário. A direção avalia o pedido e responde na aplicação.',
    'Acompanhar o meu pedido', '/tuteur/demandes'),
  demande_presentation: (d) => avis(d, 'Foi recebido um pedido de apresentação', 'Pedido de apresentação recebido',
    'Foi recebido um pedido de apresentação. Está à sua espera na aplicação.',
    'Abrir o pedido', '/tuteur/demandes'),
  classe_validee: (d) => avis(d, 'A sua turma está pronta', 'A sua turma está pronta',
    'A turma correspondente ao seu pedido está pronta. Falta atribuir-lhe o docente; será avisado.',
    'Ver a turma', '/tuteur/demandes'),
  // SUIVI-ATTENTE (12/11/2026) : courriel de l'enseignant a l'affectation.
  enseignant_affecte: (d) => {
    if (d.portee === 'classe') {
      const P = PRECISIONS_PT
      const n = Number(d.eleves_n)
      const tranche = d.public === 'adulte' ? 'adultos' : d.public === 'enfant' ? 'crianças' : ''
      const eleves = Number.isInteger(n) && n > 0 ? `Alunos: ${n}${tranche ? ` (${tranche})` : ''}.` : ''
      const q = quandSeance(d, P.locale, P.a)
      const detail = [typeof d.classe === 'string' && d.classe ? P.classe(d.classe) : '', eleves, q ? `Primeira aula: ${q}.` : ''].filter(Boolean).join(' ')
      return avis(d, 'É-lhe confiada uma turma', 'É-lhe confiada uma turma',
        avec('É-lhe confiada uma turma.', detail)
          + ' Apresente-se às famílias a partir da aplicação: já existe uma mensagem redigida e pode modificá-la.',
        'Apresentar-me', '/enseignant/classes')
    }
    return avis(d, 'Foi atribuído um docente à turma', 'A sua turma já tem docente',
    'Foi atribuído um docente à turma. Encontra o nome e os horários na aplicação.',
    'Ver a turma', '/tuteur/demandes')
  },
  // SUIVI-ATTENTE (12/11/2026): «Tudo pronto» (etapa 5), para a família ou o aluno
  // adulto, nunca para uma criança.
  // CY-S1 (01/12/2026) : la veille du premier cours, le second et dernier courriel de la famille sur le parcours
  // d'une demande (directeur : l'affectation et le debut des cours).
  premier_cours_demain: (d) => {
    const P = PRECISIONS_PT
    if (d.portee === 'soi') {
      return avis(d, 'A sua primeira aula é amanhã', 'A sua primeira aula é amanhã',
        avec('É amanhã: a sua primeira aula.', precisions(d, P, { premiere: true })) + ' Lembre-se de entrar alguns minutos antes pela aplicação.',
        'Ver a minha turma', '/eleve')
    }
    return avis(d, 'A primeira aula é amanhã', 'A primeira aula é amanhã',
      avec('É amanhã: a primeira aula.', precisions(d, P, { premiere: true })) + ' Lembre-se de entrar alguns minutos antes pela aplicação.',
      'Ver a turma', '/tuteur')
  },
  tout_est_pret: (d) => {
    const P = PRECISIONS_PT
    if (d.portee === 'soi') {
      return avis(d, 'Tudo pronto para a sua primeira aula', 'Tudo pronto',
        avec('Tudo pronto: a sua turma, o seu docente e o seu horário estão confirmados.', precisions(d, P, { premiere: true }))
          + ' Pode acompanhar na aplicação.',
        'Ver o acompanhamento', '/eleve')
    }
    return avis(d, 'Tudo pronto para a primeira aula', 'Tudo pronto',
      avec('Tudo pronto: a turma, o docente e o horário estão confirmados.', precisions(d, P, { premiere: true }))
        + ' Pode acompanhar na aplicação.',
      'Ver o acompanhamento', '/tuteur/demandes')
  },
  demande_close: (d) => avis(d, 'O seu pedido foi encerrado', 'O seu pedido foi encerrado',
    'O seu pedido de horário foi encerrado. A resposta da direção está na aplicação.',
    'Ler a resposta', '/tuteur/demandes'),
  classe_changee: (d) => avis(d, 'Mudança de turma, mesmo horário', 'Mudança de turma',
    'Um aluno do seu agregado familiar passou para outra turma, no mesmo horário.',
    'Ver o detalhe', '/tuteur/demandes'),
  // Ficha de 27/10/2026, linha 15: os nove eventos de turmas e sessões.
  // COURRIELS-UX (UX-026, FN-108) : la classe, l'enfant, la premiere seance et son fuseau.
  classe_creee: (d) => {
    if (d.portee === 'classe') {
      return avis(d, 'É criada uma turma', 'É criada uma turma',
        avec('Acaba de ser criada uma turma.', precisions(d, PRECISIONS_PT, { eleves: false, premiere: true })) + ' Os alunos e o horário estão na aplicação.',
        'Ver as minhas turmas', '/enseignant/classes')
    }
    return avis(d, 'A sua turma está criada', 'A sua turma está criada',
      avec(d.portee === 'foyer' ? 'É criada uma turma para o seu agregado familiar.' : 'A sua turma está criada.', precisions(d, PRECISIONS_PT, { premiere: true })) + ' O professor e todo o horário estão na aplicação.',
      'Ver o horário', '/tuteur')
  },
  enseignant_change: (d) => avis(d, 'O professor da turma muda', 'O professor da turma muda',
    'Outro professor assume a turma, no mesmo horário. O nome está na aplicação.',
    'Ver a turma', '/tuteur'),
  eleve_inscrit: (d) => {
    if (d.portee === 'foyer') {
      return avis(d, 'Uma inscrição numa turma', 'Uma inscrição numa turma',
        avec('Um aluno do seu agregado familiar junta-se a uma turma.', precisions(d, PRECISIONS_PT, { premiere: true })) + ' O professor e todo o horário estão na aplicação.',
        'Ver a turma', '/tuteur')
    }
    if (d.portee === 'soi') {
      return avis(d, 'Junta-se a uma turma', 'Junta-se a uma turma',
        avec('Junta-se a uma turma.', precisions(d, PRECISIONS_PT, { premiere: true })) + ' O seu professor e todo o seu horário estão na aplicação.',
        'Ver a minha turma', '/eleve')
    }
    return avis(d, 'Um aluno junta-se à sua turma', 'Um aluno junta-se à sua turma',
      avec('Um aluno junta-se à sua turma.', precisions(d, PRECISIONS_PT, { eleves: false })) + ' A ficha está na aplicação.',
      'Ver as minhas turmas', '/enseignant/classes')
  },
  eleve_retire: (d) => avis(d, 'Um aluno deixa a sua turma', 'Um aluno deixa a sua turma',
    'Um aluno deixa a sua turma. A lista atualizada está na aplicação.',
    'Ver as minhas turmas', '/enseignant/classes'),
  creneau_change: (d) => {
    // I5 (13/11/2026) : l'avis de la direction n'est pas celui d'une famille.
    const cause = causeConversionRefusee(d)
    if (cause) {
      return avis(d, MOTS_CONVERSION_REFUSEE_PT.sujet, MOTS_CONVERSION_REFUSEE_PT.sujet,
        MOTS_CONVERSION_REFUSEE_PT.phrase(nomClasse(d), cause), MOTS_CONVERSION_REFUSEE_PT.bouton,
        '/admin/operations/planning')
    }
    const annonce = phraseChangementHeure(d, MOTS_CHANGEMENT_HEURE_PT)
    if (annonce) {
      return avis(d, 'A hora da sua aula muda', 'A hora da sua aula muda', annonce,
        'Ver o meu horário', '/tuteur')
    }
    return avis(d, 'O horário da turma muda', 'O horário da turma muda',
      'O horário da turma muda. O novo horário está na aplicação.',
      'Ver o novo horário', '/tuteur')
  },
  seance_annulee: (d) => {
    const quand = quandSeance(d, 'pt-PT', 'às')
    return avis(d, 'Uma sessão está anulada', 'Uma sessão está anulada',
      avec(quand ? `A sessão de ${quand} está anulada.` : 'Uma sessão da turma está anulada.', precisions(d, PRECISIONS_PT)),
      'Ver o planeamento', '/tuteur')
  },
  seance_deplacee: (d) => {
    const quand = quandSeance(d, 'pt-PT', 'às')
    return avis(d, 'Uma sessão foi adiada', 'Uma sessão foi adiada',
      quand ? `Uma sessão passa para ${quand}.` : 'Uma sessão da turma passa para outro horário. O novo horário está na aplicação.',
      'Ver o novo horário', '/tuteur')
  },
  enseignante_absente: (d) => {
    const quand = quandSeance(d, 'pt-PT', 'às')
    return avis(d, 'O professor está ausente numa sessão', 'O professor está ausente numa sessão',
      (quand ? `O professor está ausente na sessão de ${quand}.` : 'O professor está ausente numa sessão da turma.')
        + ' A direção mantém-no informado.',
      'Ver o planeamento', '/tuteur')
  },
  // A3 (31/10/2026) : le titulaire n’est pas entré dans la salle.
  remplacement_avertissement: (d) => avis(d, 'Ainda não está na sala', 'Ainda não está na sala',
    (typeof d.minutes === 'string' ? `Entre nos próximos ${d.minutes} minutos` : 'Entre o quanto antes') + ': depois desse prazo, se um professor se tiver oferecido para o substituir, perde o acesso à sessão de hoje.',
    'Ver o meu dia', '/enseignant/journee'),
  remplacement_pre_alerte: (d) => avis(d, 'Está a preparar-se uma substituição', 'Está a preparar-se uma substituição',
    'Um professor ainda não está na sua sala. Indique que está pronto em Substituições.',
    'Ver as substituições', '/enseignant/journee/remplacements'),
  remplacement_inutile: (d) => avis(d, 'A substituição já não é necessária', 'A substituição já não é necessária',
    'O professor da turma chegou. Obrigado por ter estado pronto.',
    'Ver as substituições', '/enseignant/journee/remplacements'),
  titulaire_en_retard: (d) => avis(d, 'O professor titular está atrasado', 'O professor titular está atrasado',
    d.portee === 'direction' ? 'Um professor titular não entrou na sua sala. Procura-se um substituto.' : 'A academia procura um substituto: fiquem na sala.',
    'Abrir a aplicação', '/tuteur'),
  // A3-bis (02/11/2026).
  // SNT (03/11/2026).
  seance_reportee: (d) => {
    const quand = quandSeance(d, 'pt-PT', 'às')
    return avis(d, 'Uma sessão é adiada', 'Uma sessão é adiada',
      (quand ? `A sessão de ${quand} não se realizou: é adiada.` : 'Uma sessão da turma não se realizou: é adiada.')
        + ' A nova data será indicada na aplicação.',
      'Ver o planeamento', '/tuteur')
  },
  seance_reportee_direction: (d) => {
    const quand = quandSeance(d, 'pt-PT', 'às')
    const classe = typeof d.classe === 'string' ? ` da turma ${d.classe}` : ''
    const ens = typeof d.enseignant === 'string' ? ` Professor da turma: ${d.enseignant}.` : ''
    const delai = typeof d.minutes === 'string' ? ` em ${d.minutes} minutos` : ''
    return avis(d, 'Sessão adiada: defina a nova data', 'Sessão adiada: defina a nova data',
      `Nenhum professor entrou na sala${classe}${quand ? `, sessão de ${quand}` : ''}${delai}: a sessão é adiada.${ens} Defina a nova data no calendário.`,
      'Ver o calendário', '/admin/operations/planning')
  },
  remplacement_personne_en_salle: (d) => {
    const quand = quandSeance(d, 'pt-PT', 'às')
    const classe = typeof d.classe === 'string' ? ` da turma ${d.classe}` : ''
    const ens = typeof d.enseignant === 'string' ? ` Professor da turma: ${d.enseignant}.` : ''
    return avis(d, 'Ninguém está na sala', 'Ninguém está na sala',
      `Nem o professor nem um substituto entrou na sala${classe}${quand ? `, sessão de ${quand}` : ''}.${ens} Procure um substituto ou avise as famílias.`,
      'Ver o calendário', '/admin/operations/planning')
  },
  remplacant_arrive: (d) => avis(d, 'Chega um professor substituto', 'Chega um professor substituto',
    'Chega um professor substituto: fiquem na sala.',
    'Abrir a aplicação', '/tuteur'),
  classe_supprimee: (d) => avis(d, 'A turma está encerrada', 'A turma está encerrada',
    avec('A turma está encerrada.', precisions(d, PRECISIONS_PT)) + ' A direção entra em contacto consigo sobre o que se segue.',
    'Abrir a aplicação', '/tuteur'),
  remplacement_propose: (d) => avis(d, 'É-lhe proposta uma substituição', 'É-lhe proposta uma substituição',
    'É-lhe proposta a substituição de uma aula. Responda na aplicação para que a turma fique assegurada.',
    'Ver a substituição', '/enseignant/journee/remplacements'),
  remplacement_pris: (d) => avis(d, 'A substituição foi atribuída', 'A substituição foi atribuída',
    'A substituição da aula foi atribuída.',
    'Ver o meu dia', '/enseignant/journee/remplacements'),
  controle_mission_attribuee: (d) => avis(d, 'Foi-lhe atribuída uma missão de controlo', 'Nova missão de controlo',
    'Foi-lhe atribuída uma missão de controlo.', 'Abrir a missão', '/controleur'),
  controle_mission_non_controlee: (d) => avis(d, 'Uma missão ficou sem verificação', 'Missão sem verificação',
    'Uma missão de controlo ficou sem verificação.', 'Ver os sorteios', '/admin/securite-audit/tirages'),
  paiement_relance: (d) => {
    if (d.premier === true) {
      const dias = typeof d.remboursement_jours === 'number' && d.remboursement_jours > 0 ? `${d.remboursement_jours} dias` : 'dias'
      return avis(d, 'Último passo: pagar para reservar a vaga', 'Último passo: pagar',
        `As suas turmas estão prontas. Só falta atribuir o professor. Recebemos muitas contas falsas, spam e burlas, e não podemos contratar um professor para uma conta criada por curiosidade. Pagar antes da primeira aula mostra-nos que é a sério. Pode cancelar nos ${dias} seguintes ao primeiro pagamento: reembolsamos o que não foi frequentado.`,
        'Pagar', '/tuteur/foyer/recharge')
    }
    const j = typeof d.jours_avant === 'number' ? d.jours_avant : null
    const quand = j === null ? 'em breve' : j === 0 ? 'hoje' : j === 1 ? 'amanhã' : `dentro de ${j} dias`
    return avis(d, `Um pagamento vence ${quand}`, 'Um pagamento está a vencer',
      `O pagamento do mês vence ${quand}. Efetua-se na aplicação, na secção Pagamentos, para que as aulas continuem sem interrupção.`,
      'Efetuar o pagamento', '/tuteur/foyer/recharge')
  },
  acces_suspendu_paiement: (d) => avis(d, 'Um acesso está suspenso', 'Um acesso está suspenso',
    'O pagamento do mês não foi recebido: o acesso à turma está suspenso. Volta assim que o pagamento for recebido.',
    'Efetuar o pagamento', '/tuteur/foyer/recharge'),
  acces_retabli_paiement: (d) => avis(d, 'O acesso foi restabelecido', 'O acesso foi restabelecido',
    'O pagamento foi recebido: o acesso à turma foi restabelecido.', 'Abrir a aplicação', '/tuteur/foyer/recharge'),
  paiement_recu: (d) => {
    const m = montantLisible(d, PAROLE.locale)
    return avis(d, 'O pagamento foi recebido', 'O pagamento foi recebido',
      m === null ? 'O pagamento foi recebido. O saldo está atualizado na aplicação.'
        : `O pagamento de ${m} foi recebido. O saldo está atualizado na aplicação.`,
      'Abrir a aplicação', '/tuteur/foyer/recharge')
  },
  // FN-115b (02/11/2026) : remboursement et contestation d'un paiement.
  remboursement_effectue: (d) => {
    const m = montantLisible(d, PAROLE.locale)
    return avis(d, 'Foi feito um reembolso', 'Foi feito um reembolso',
      m === null ? 'Foi feito um reembolso no meio de pagamento utilizado. O saldo está atualizado na aplicação.'
        : `Foi feito um reembolso de ${m} no meio de pagamento utilizado. O saldo está atualizado na aplicação.`,
      'Abrir a aplicação', '/tuteur/foyer/recharge')
  },
  litige_ouvert: (d) => {
    const m = montantLisible(d, PAROLE.locale)
    return avis(d, 'Um pagamento está contestado junto do banco', 'Um pagamento está contestado',
      m === null ? 'Um pagamento está contestado junto do banco. Durante a análise, os alunos em causa não têm acesso às sessões nem aos recursos. Se for um erro, escreva-nos.'
        : `Um pagamento de ${m} está contestado junto do banco. Durante a análise, os alunos em causa não têm acesso às sessões nem aos recursos. Se for um erro, escreva-nos.`,
      'Abrir a aplicação', '/tuteur/foyer/recharge')
  },
  litige_clos: (d) => {
    const f = montantLisible({ montant_mineur: d.frais_mineur, devise: d.devise }, PAROLE.locale)
    return avis(d, 'A contestação está encerrada', 'A contestação está encerrada',
      d.issue === 'gagne' ? 'O banco deu razão à academia: o pagamento é restabelecido e o acesso volta assim que o mês estiver novamente pago.'
        : f === null ? 'O banco deu-lhe razão: o pagamento é tratado como um reembolso total. As despesas da contestação são acrescentadas ao saldo da família.'
        : `O banco deu-lhe razão: o pagamento é tratado como um reembolso total. As despesas da contestação (${f}) são acrescentadas ao saldo da família.`,
      'Abrir a aplicação', '/tuteur/foyer/recharge')
  },
  invitation_foyer: (d) => {
    const qui = typeof d.invite_par === 'string' && d.invite_par.trim() ? d.invite_par.trim() : 'Um membro da sua família'
    const code = typeof d.code === 'string' && /^[A-Z0-9]{4}-[A-Z0-9]{4}-[A-Z0-9]{4}$/.test(d.code) ? d.code : null
    const lien = `${APP}/#/connexion${code ? `?mode=creer&foyer=1&code=${code}` : ''}`
    const fin = dateLongue(d.expire_le, PAROLE.locale)
    return {
      sujet: `${qui} enviou-lhe um convite para o agregado familiar na Rewayah Academy`,
      apercu: `${qui} enviou-lhe um convite para acompanharem juntos as aulas da família.`,
      titre: 'Tem um convite para um agregado familiar',
      blocs: [
        { type: 'texte', texte: PAROLE.salutSeul },
        { type: 'texte', texte: `${qui} enviou-lhe um convite para se juntar ao respetivo agregado familiar na Rewayah Academy, para acompanharem juntos as aulas da família.` },
        ...(code
          ? [{ type: 'texte', texte: 'Crie a sua conta com este endereço de e-mail, ou inicie sessão se já tiver uma. O seu código de convite:' } as const, { type: 'code', code } as const]
          : [{ type: 'texte', texte: 'Inicie sessão com este endereço de e-mail: o convite está à sua espera na aplicação.' } as const]),
        { type: 'bouton', libelle: 'Abrir o convite', href: lien },
        ...(code ? [{ type: 'texte', texte: 'O código só funciona com este endereço, e uma única vez.' } as const] : []),
        { type: 'note', texte: (fin ? `O convite é válido até ${fin}. ` : '') + 'Se não conhecer esta pessoa, ignore esta mensagem.' },
      ],
    }
  },
  lien_inscription: (d) => {
    const quand = dateLongue(d.date_reponse, PAROLE.locale)
    // PE-A1 (20/11/2026) : le nom du formulaire est ecrit en francais ; il n'est pas cite ici.
    const formulaire = nomFormulaireDans(d, null)
    const nom = formulaire ? ` «${formulaire}»` : ''
    const rappel = `${quand ? `Em ${quand}, respondeu` : 'Respondeu'} ao nosso formulário${nom}.`
    return {
      sujet: 'A sua candidatura à Rewayah Academy: crie a sua conta',
      apercu: rappel,
      titre: 'A sua candidatura continua na aplicação',
      blocs: [
        { type: 'texte', texte: bonjour(d, PAROLE) },
        { type: 'texte', texte: rappel },
        { type: 'texte', texte: 'Este formulário servia para apresentar a sua candidatura para ensinar o Alcorão na Rewayah Academy, em turmas pequenas e por vídeo.' },
        { type: 'texte', texte: 'As candidaturas fazem-se agora na aplicação da Rewayah Academy, e as suas respostas já lá estão. Crie a sua conta com o mesmo endereço de e-mail do formulário: a sua candidatura será encontrada automaticamente.' },
        { type: 'bouton', libelle: 'Criar a minha conta', href: `${APP}/#/connexion?mode=creer&candidature=1${codeCandidat(d)}` },
        { type: 'texte', texte: 'Nada a pagar: candidatar-se e criar a conta são gratuitos. Nenhum candidato paga, em nenhuma fase, e a academia nunca lhe pedirá dinheiro.' },
        { type: 'note', texte: 'Nunca lhe pediremos uma palavra-passe nem um pagamento por mensagem. A ligação conduz ao nosso endereço oficial, app.rewayahacademy.com. Se não preencheu este formulário, ignore esta mensagem.' },
      ],
    }
  },
  // C4 CANDIDATS (03/12/2026) : l'accuse de reception d'une candidature d'enseignant ; meme sens que le francais.
  candidature_recue: (d) => ({
    sujet: 'Recebemos a sua candidatura',
    apercu: 'Obrigado. A direção vai ler o seu processo.',
    titre: 'Recebemos a sua candidatura',
    blocs: [
      { type: 'texte', texte: bonjour(d, PAROLE) },
      { type: 'texte', texte: 'Recebemos a sua candidatura para ensinar o Alcorão na Rewayah Academy. Obrigado pela sua confiança.' },
      { type: 'texte', texte: 'A direção lê cada processo, um a um. A sua candidatura ainda não está aceite: não lhe podemos dar um prazo, porque depende do número de candidaturas e das turmas que abrimos.' },
      { type: 'texte', texte: 'O que se segue:\n1. A direção analisa o seu processo.\n2. Se o seu perfil corresponder às turmas que abrimos, propõe-lhe uma entrevista por vídeo, «Vamos conhecer-nos». Receberá então um e-mail e escolherá o seu momento na aplicação.\n3. Pode acompanhar a sua candidatura a qualquer momento na aplicação, separador «Dossier».' },
      { type: 'texte', texte: 'Entretanto, leia o guia do professor: a remuneração, as horas, a espera por uma turma e as nossas regras. Responde à maioria das perguntas.' },
      { type: 'bouton', libelle: GUIDE_PT.libelle, href: GUIDE },
      { type: 'texte', texte: 'Uma pergunta ou uma dificuldade? Escreva à direção a partir do separador «Messages» da aplicação.' },
      { type: 'texte', texte: 'Não há nada a pagar, em nenhuma etapa.' },
      { type: 'note', texte: 'O guia abre-se na aplicação, depois de iniciar sessão com este endereço.' },
    ],
  }),
  message_libre: (d) => libre(d, PAROLE.sujetLibre),
  nouvelles: (d) => libre(d, PAROLE.sujetLibre),
}

export const PORTUGAIS: LangueEcrite = {
  modeles: MODELES,
  raisons: RAISON,
  desinscription: 'Deixar de receber estes e-mails',
  guide: GUIDE_PT,
}
