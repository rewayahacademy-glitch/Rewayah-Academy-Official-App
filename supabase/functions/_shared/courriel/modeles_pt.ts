// Les e-mails en portugais, ecrits a la main (portugais europeen, tournures
// neutres). Ils suivent le sens du francais (`modeles_fr.ts`) ; memes liens,
// memes boutons. Competence `mots-rewayah`.

import { APP } from './gabarit.ts'
import { GUIDE, type MotsGuide, type MotsInstaller } from './outils.ts'
import { causeConversionRefusee, nomClasse, type MotsConversionRefusee } from './outils.ts'
import { avec, avisDans, bonjour, dateLongue, type Fabrique, type LangueEcrite, libre, type Parole, montantLisible, soldeVerifie, placementAPayer,
  precisions, type Precisions, phraseChangementHeure, type MotsChangementHeure} from './outils.ts'
import { quandSeance, codeCandidat } from './modeles_fr.ts'
import { nomFormulaireDans } from './outils.ts'
import { quotidien } from './modeles_quotidien.ts'
import { resumeDirection } from './modeles_resume_direction.ts'
import { avecMotifAnnulation, type MotsMotifAnnulation } from './outils.ts'
import { admissionPlacee, type MotsAdmissionPlacee, ouvreUnDossier } from './outils.ts'
import { quandLocal } from './outils.ts'

/// H15 (18/12/2026) : la ligne d'installation de l'application et la raison d'un courriel de repli, dans cette langue.
export const INSTALLER_PT: MotsInstaller = {
  cours: 'Instale a aplicação para receber no seu telemóvel os alertas das suas aulas.',
  candidature: 'Instale a aplicação no seu telemóvel para acompanhar a sua candidatura.',
  libelle: 'Instalar a aplicação',
  repli: 'Os alertas da aplicação não chegam ao seu telemóvel: por isso recebe este e-mail.',
  libelleRepli: 'Ativar as notificações',
}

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

/// H27-BIS (19/12/2026) : pourquoi une seance est annulee (`avecMotifAnnulation`), les phrases de l'application.
export const MOTIF_ANNULATION_PT: MotsMotifAnnulation = {
  accesSuspenduEnseignant: 'Nenhum aluno podia entrar (acesso suspenso): nem substituição nem adiamento.',
  accesSuspenduFamille: 'O acesso às aulas estava suspenso: nem substituição nem adiamento.',
  aucunEleve: 'Não havia nenhum aluno inscrito: nem substituição nem adiamento.',
  classeFermee: 'A turma está encerrada.',
  classeFermeeAvec: (m) => `A turma está encerrada: «${m}».`,
  coursArrete: 'As aulas individuais terminaram.',
  coursArreteAvec: (m) => `As aulas individuais terminaram: «${m}».`,
  libre: (m) => `Motivo: «${m}».`,
  suite: 'O motivo completo encontra-se na aplicação.',
  lireLaSuite: 'Ler mais',
}

const avis = avisDans(PAROLE)

// H19-D (S1-3, 18/12/2026) : « Accepter et placer » ; voir `admissionPlacee` (outils.ts).
export const ADMISSION_PLACEE_PT: MotsAdmissionPlacee = {
  phrase: 'A direção aceitou o seu pedido. O seu espaço está aberto.',
  rejoint: (prenom, classe) => prenom === null
    ? (classe ? `Entra na turma «${classe}».` : 'Entra na sua turma.')
    : (classe ? `${prenom} entra na turma «${classe}».` : `${prenom} entra na sua turma.`),
  sansEnseignant: 'Falta atribuir-lhe o docente; será avisado.',
  aPlacer: (noms, soi) => `${noms === null ? 'Para as suas próprias aulas' : soi ? `Para si e para ${noms}` : `Para ${noms}`}, escolha um horário na aplicação, entre os que estão abertos; avisamos assim que uma turma estiver pronta.`,
  paiement: 'O primeiro pagamento faz-se no início, antes da primeira aula.',
  voirClasse: 'Ver a turma',
  voirClasses: 'Ver as turmas',
  choisir: 'Escolher um horário',
}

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

/// La phrase courte d'un refus d'admission (meme sens que REFUS_ADMISSION_FR ; la famille ne voit jamais le motif interne).
const REFUS_ADMISSION: Record<string, string> = {
  refus_general: 'Não podemos dar seguimento ao seu pedido de momento.',
  refus_niveau: 'Não podemos dar seguimento ao seu pedido: o nível pedido ainda não é proposto.',
  refus_besoins: 'Não podemos dar seguimento ao seu pedido: as nossas turmas ainda não correspondem ao que procura.',
  refus_sans_reponse: 'Não podemos dar seguimento ao seu pedido: não recebemos resposta à nossa última mensagem.',
}

/// H4-BIS (18/12/2026) : la phrase courte d'un refus ou d'une pause d'un candidat enseignant, d'apres le modele
/// du geste ; les memes phrases que l'ecran du candidat (`recrutement.portail.modeles`).
const DECISION_CANDIDAT_PT: Record<string, string> = {
  refus_general: 'Após análise, a academia não dá seguimento à sua candidatura por agora.',
  refus_niveau: 'A academia não dá seguimento à sua candidatura por agora: o nível pedido não foi atingido.',
  refus_besoins: 'A academia não dá seguimento à sua candidatura por agora: hoje não precisa deste perfil.',
  refus_sans_reponse: 'A academia não dá seguimento à sua candidatura: não recebeu resposta à sua última mensagem.',
  pause_attente_besoin: 'A academia deixa a sua candidatura de lado: hoje não precisa deste perfil.',
  pause_attente_informations: 'A academia aguarda uma informação sua para continuar. Escreva-lhe a partir do separador «Messages» da aplicação.',
  pause_demande_candidat: 'A sua candidatura está em pausa, a seu pedido.',
  pause_general: 'A academia colocou a sua candidatura em pausa.',
}

const MODELES: Record<string, Fabrique> = {
  // COURRIELS-COMPLETS (11/12/2026) : les avis du quotidien (modeles_quotidien.ts), ecrits a la main.
  ...quotidien('pt', avis),
  // DIR-3 (19/12/2026) : le resume quotidien de la direction (`modeles_resume_direction.ts`).
  ...resumeDirection('pt', PAROLE),
  demande_recue: (d) => avis(d, 'Recebemos o seu pedido', 'Recebemos o seu pedido',
    'Recebemos o seu pedido de horário. A direção avalia o pedido e responde na aplicação.',
    'Acompanhar o meu pedido', '/tuteur/demandes'),
  demande_presentation: (d) => avis(d, 'Foi recebido um pedido de apresentação', 'Pedido de apresentação recebido',
    'Foi recebido um pedido de apresentação. Está à sua espera na aplicação.',
    'Abrir o pedido', '/tuteur/demandes'),
  classe_validee: (d) => d.format === 'individuel'
    ? avis(d, 'As suas aulas individuais estão prontas', 'As suas aulas individuais estão prontas',
      'Já há docente: as suas aulas individuais estão prontas. O nome e o horário estão na aplicação.',
      'Ver as aulas', '/tuteur/demandes')
    : avis(d, 'A sua turma está pronta', 'A sua turma está pronta',
    'A turma correspondente ao seu pedido está pronta. Será avisado a cada nova etapa.',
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
        d.format === 'individuel' ? 'Ver as minhas aulas' : 'Ver a minha turma', '/eleve')
    }
    return avis(d, 'A primeira aula é amanhã', 'A primeira aula é amanhã',
      avec('É amanhã: a primeira aula.', precisions(d, P, { premiere: true })) + ' Lembre-se de entrar alguns minutos antes pela aplicação.',
      d.format === 'individuel' ? 'Ver as aulas' : 'Ver a turma', '/tuteur')
  },
  // RAPPEL-COURS (02/01/2027) : une heure avant chaque cours, a qui le telephone ne recoit pas.
  rappel_cours: (d) => {
    const P = PRECISIONS_PT
    const q = quandLocal(d, 'debut_local', P.locale, P.a)
    if (d.portee === 'sans_eleve') {
      return avis(d, 'Não há aula: nenhum aluno é esperado', 'Não há aula: nenhum aluno é esperado',
        avec(`Nenhum aluno é esperado na sua aula${q ? ` (${q})` : ''}: não precisa de vir.`, precisions(d, P, { eleves: false })) + ' Se isso mudar antes da hora, receberá um lembrete.', 'Abrir a aplicação', '/enseignant/journee')
    }
    const foyer = d.portee === 'foyer'
    return avis(d, foyer ? 'Uma aula começa em breve' : 'A sua aula começa em breve', foyer ? 'Uma aula começa em breve' : 'A sua aula começa em breve',
      avec(foyer ? `Lembramos a aula da sua família${q ? `: ${q}` : ''}.` : `Lembramos a sua aula${q ? `: ${q}` : ''}.`, precisions(d, P, { eleves: foyer })) + ' Entre alguns minutos antes, pela aplicação.',
      'Abrir a aplicação', foyer ? '/tuteur' : d.portee === 'soi' ? '/eleve' : '/enseignant/journee')
  },
  tout_est_pret: (d) => {
    const P = PRECISIONS_PT
    // Un cours individuel n'a pas de nom de classe a dire.
    const seul = d.format === 'individuel'
    const dit = precisions(seul ? { ...d, classe: undefined } : d, P, { premiere: true })
    if (d.portee === 'soi') {
      return avis(d, 'Tudo pronto para a sua primeira aula', 'Tudo pronto',
        avec(seul
          ? 'Tudo pronto: as suas aulas individuais, o seu docente e o seu horário estão confirmados.'
          : 'Tudo pronto: a sua turma, o seu docente e o seu horário estão confirmados.', dit)
          + ' Pode acompanhar na aplicação.',
        'Ver o acompanhamento', '/eleve')
    }
    return avis(d, 'Tudo pronto para a primeira aula', 'Tudo pronto',
      avec(seul
          ? 'Tudo pronto: as aulas individuais, o docente e o horário estão confirmados.'
          : 'Tudo pronto: a turma, o docente e o horário estão confirmados.', dit)
        + ' Pode acompanhar na aplicação.',
      'Ver o acompanhamento', '/tuteur/demandes')
  },
  demande_close: (d) => avis(d, 'O seu pedido foi encerrado', 'O seu pedido foi encerrado',
    'O seu pedido de horário foi encerrado. A resposta da direção está na aplicação.',
    'Ler a resposta', '/tuteur/demandes'),
  classe_changee: (d) => {
    // 02/01/2027 : l'horaire change aussi ; la nouvelle classe et le prochain cours se disent.
    if (d.horaire_change === true) {
      const soi = d.portee === 'soi'
      return avis(d, 'Nova turma e novo horário', 'Nova turma e novo horário',
        avec(soi ? 'Passa para outra turma, com um horário diferente.' : 'Um aluno do seu agregado familiar passa para outra turma, com um horário diferente.', precisions(d, PRECISIONS_PT, { premiere: true })) + ' Todo o novo horário está na aplicação.',
        'Ver a nova turma', soi ? '/eleve' : '/tuteur')
    }
    return avis(d, 'Mudança de turma, mesmo horário', 'Mudança de turma',
    'Um aluno do seu agregado familiar passou para outra turma, no mesmo horário.',
    'Ver o detalhe', '/tuteur/demandes')
  },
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
    if (d.format === 'individuel') {
      return avis(d, 'O horário das aulas individuais muda', 'O horário das aulas individuais muda',
        'O horário das aulas individuais muda. O novo horário está na aplicação.',
        'Ver o novo horário', '/tuteur')
    }
    return avis(d, 'O horário da turma muda', 'O horário da turma muda',
      'O horário da turma muda. O novo horário está na aplicação.',
      'Ver o novo horário', '/tuteur')
  },
  seance_annulee: (d) => {
    const quand = quandSeance(d, 'pt-PT', 'às')
    return avecMotifAnnulation(avis(d, 'Uma sessão está anulada', 'Uma sessão está anulada',
      avec(quand ? `A sessão de ${quand} está anulada.` : d.format === 'individuel' ? 'Uma sessão está anulada.' : 'Uma sessão da turma está anulada.', precisions(d, PRECISIONS_PT)),
      'Ver o planeamento', '/tuteur'), d, MOTIF_ANNULATION_PT, '/tuteur')
  },
  seance_deplacee: (d) => {
    const quand = quandSeance(d, 'pt-PT', 'às')
    return avis(d, 'Uma sessão foi adiada', 'Uma sessão foi adiada',
      quand ? `Uma sessão passa para ${quand}.` : 'Uma sessão passa para outro horário. O novo horário está na aplicação.',
      'Ver o novo horário', '/tuteur')
  },
  enseignante_absente: (d) => {
    const quand = quandSeance(d, 'pt-PT', 'às')
    return avis(d, 'O professor está ausente numa sessão', 'O professor está ausente numa sessão',
      (quand ? `O professor está ausente na sessão de ${quand}.` : 'O professor está ausente numa sessão.')
        + ' A direção mantém-no informado.',
      'Ver o planeamento', '/tuteur')
  },
  // A3 (31/10/2026) : le titulaire n’est pas entré dans la salle.
  remplacement_avertissement: (d) => avis(d, 'Não está na sala', 'Não está na sala',
    (typeof d.minutes === 'string' ? `Entre nos próximos ${d.minutes} minutos` : 'Entre o quanto antes') + ': depois desse prazo, se um professor se tiver oferecido para o substituir, perde o acesso à sessão de hoje.',
    'Ver o meu dia', '/enseignant/journee'),
  remplacement_pre_alerte: (d) => avis(d, 'Está a preparar-se uma substituição', 'Está a preparar-se uma substituição',
    'Um professor ainda não está na sua sala. Indique que está pronto em Substituições.',
    'Ver as substituições', '/enseignant/journee/remplacements'),
  remplacement_inutile: (d) => avis(d, 'A substituição já não é necessária', 'A substituição já não é necessária',
    'O professor chegou. Obrigado por ter estado pronto.',
    'Ver as substituições', '/enseignant/journee/remplacements'),
  titulaire_en_retard: (d) => avis(d, 'O professor titular não está na sala', 'O professor titular não está na sala',
    d.portee === 'direction' ? 'Um professor titular não está na sua sala. Procura-se um substituto.' : 'A academia procura um substituto: fiquem na sala.',
    'Abrir a aplicação', '/tuteur'),
  // A3-bis (02/11/2026).
  // SNT (03/11/2026).
  seance_reportee: (d) => {
    const quand = quandSeance(d, 'pt-PT', 'às')
    return avis(d, 'Uma sessão é adiada', 'Uma sessão é adiada',
      (quand ? `A sessão de ${quand} não se realizou: é adiada.` : 'Uma sessão não se realizou: é adiada.')
        + ' A nova data será indicada na aplicação.',
      'Ver o planeamento', '/tuteur')
  },
  seance_reportee_fixee: (d) => {
    const quand = quandSeance(d, 'pt-PT', 'às')
    return avis(d, 'A sessão adiada tem nova data', 'A sessão adiada tem nova data',
      avec(quand ? `A sessão adiada realiza-se a ${quand}.` : 'A sessão adiada tem nova data: está na aplicação.',
        precisions(d, PRECISIONS_PT)),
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
  // ALERTES-SERVEUR (11/12/2026) : a la direction, poses par le serveur.
  paie_versement_manquant: (d) => {
    const n = typeof d.nombre === 'number' && d.nombre > 1 ? d.nombre : 1
    return avis(d, 'Uma transferência de pagamento ainda não foi registada', 'Transferência de pagamento a registar',
      (n > 1 ? `Nenhuma transferência registada para ${n} professores pelo pagamento do mês passado.` : 'Uma transferência de pagamento do mês passado ainda não foi registada.')
        + ' O pagamento é enviado até ao dia 5, no máximo.',
      'Registar uma transferência', '/admin/finance/paiements')
  },
  remboursement_du: (d) => avis(d, 'Um primeiro mês pago deve ser reembolsado', 'Reembolso a confirmar',
    d.motif === 'delai_depasse'
      ? 'Nenhuma turma foi encontrada a tempo para um pedido de horário: o primeiro mês pago deve ser reembolsado.'
      : 'Um primeiro mês pago para um pedido de horário deve ser reembolsado.',
    'Confirmar o reembolso', '/admin/finance/paiements'),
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
  // H23 (18/12/2026) : o dia e a hora da sessão na hora do professor (ver modeles_fr.ts).
  remplacement_propose: (d) => {
    const quand = quandSeance(d, PRECISIONS_PT.locale, PRECISIONS_PT.a)
    return avis(d, 'É-lhe proposta uma substituição', 'É-lhe proposta uma substituição',
      (quand ? `É-lhe proposta a substituição de uma aula a ${quand}.` : 'É-lhe proposta a substituição de uma aula.')
        + ' Responda na aplicação para que a aula fique assegurada.',
      'Ver a substituição', '/enseignant/journee/remplacements')
  },
  // H17 (18/12/2026) : a frase própria do substituto (ver modeles_fr.ts).
  remplacement_pris: (d) => d.portee === 'remplacant_maintenant'
    ? avis(d, 'A sessão é-lhe confiada', 'A sessão é-lhe confiada',
      'A sessão é-lhe confiada como substituto: entre na sala agora, a sessão já começou.',
      'Ver o meu dia', '/enseignant/journee')
    : d.portee === 'remplacant'
      ? avis(d, 'É-lhe confiada uma sessão', 'É-lhe confiada uma sessão',
        (quandSeance(d, PRECISIONS_PT.locale, PRECISIONS_PT.a)
          ? `É-lhe confiada uma sessão como substituto, a ${quandSeance(d, PRECISIONS_PT.locale, PRECISIONS_PT.a)}.`
          : 'É-lhe confiada uma sessão como substituto.') + ' Encontra-a no seu dia.',
        'Ver o meu dia', '/enseignant/journee')
      : avis(d, 'A substituição foi atribuída', 'A substituição foi atribuída',
        'A substituição da aula foi atribuída.',
        'Ver o meu dia', '/enseignant/journee/remplacements'),
  controle_mission_attribuee: (d) => avis(d, 'Foi-lhe atribuída uma missão de controlo', 'Nova missão de controlo',
    'Foi-lhe atribuída uma missão de controlo.', 'Abrir a missão', '/controleur'),
  controle_mission_non_controlee: (d) => avis(d, 'Uma missão ficou sem verificação', 'Missão sem verificação',
    'Uma missão de controlo ficou sem verificação.', 'Ver os sorteios', '/admin/securite-audit/tirages'),
  paiement_relance: (d) => {
    if (d.premier === true) {
      const dias = typeof d.remboursement_jours === 'number' && d.remboursement_jours > 0 ? `${d.remboursement_jours} dias` : 'dias'
      const x = placementAPayer(d, 'pt-PT', 'às')
      if (x) {
        const quoi = x.individuel ? 'aulas individuais' : 'turma'
        const qui = x.prenom === null ? `Já tem ${quoi}` : `${x.prenom} já tem ${quoi}`
        const fin = x.limite === null ? '' : x.attend ? ` Prazo de pagamento: ${x.limite}.`
          : ` Prazo de pagamento: ${x.limite}; depois, a entrada na aula fecha até o pagamento chegar.`
        return avis(d, `${qui}: faltam pagar ${x.montant}`, qui,
          `${qui}${x.classe ? `, «${x.classe}»` : ''}: ${x.creneaux}. Pague ${x.montant} para confirmar a vaga e entrar nas aulas.${fin} Pode cancelar nos ${dias} seguintes ao primeiro pagamento: reembolsamos o que não foi frequentado.`,
          `Pagar ${x.montant}`, '/tuteur/foyer/recharge')
      }
      return avis(d, 'Último passo: pagar para reservar a vaga', 'Último passo: pagar',
        `As suas turmas estão prontas. Recebemos muitas contas falsas, spam e burlas, e não podemos guardar um lugar numa turma para uma conta criada por curiosidade. Pagar antes da primeira aula mostra-nos que é a sério. Pode cancelar nos ${dias} seguintes ao primeiro pagamento: reembolsamos o que não foi frequentado.`,
        'Pagar', '/tuteur/foyer/recharge')
    }
    const j = typeof d.jours_avant === 'number' ? d.jours_avant : null
    const quand = j === null ? 'em breve' : j === 0 ? 'hoje' : j === 1 ? 'amanhã' : `dentro de ${j} dias`
    return avis(d, `Um pagamento vence ${quand}`, 'Um pagamento está a vencer',
      `O pagamento do mês vence ${quand}. Efetua-se na aplicação, na secção Pagamentos, para que as aulas continuem sem interrupção.`,
      'Efetuar o pagamento', '/tuteur/foyer/recharge')
  },
  // S2b : un mois rembourse n'est pas un paiement oublie.
  acces_suspendu_paiement: (d) => d.cause === 'remboursement' ? avis(d, 'O seu mês foi reembolsado', 'O seu mês foi reembolsado',
    'O seu mês foi reembolsado: o acesso à turma fica suspenso. Para retomar as aulas, pague um novo mês.',
    'Abrir Pagamentos', '/tuteur/compte/paiements') : avis(d, 'Um acesso está suspenso', 'Um acesso está suspenso',
    'O pagamento do mês não foi recebido: o acesso à turma está suspenso. Volta assim que o pagamento for recebido.',
    'Efetuar o pagamento', '/tuteur/foyer/recharge'),
  acces_retabli_paiement: (d) => avis(d, 'O acesso foi restabelecido', 'O acesso foi restabelecido',
    'O pagamento foi recebido: o acesso à turma foi restabelecido.', 'Abrir a aplicação', '/tuteur/foyer/recharge'),
  // PAIEMENT A VERIFIER (25/12/2026) : la somme recue n'est pas celle demandee ; puis la verification est terminee.
  paiement_a_verifier: (d) => avis(d, 'Estamos a verificar o seu pagamento', 'Estamos a verificar o seu pagamento',
    'O valor recebido não é o que era devido. Não pague outra vez: a direção está a verificar e dar-lhe-á notícias.',
    'Abrir a aplicação', '/tuteur/foyer/recharge'),
  paiement_verifie: (d) => {
    const s = soldeVerifie(d, PAROLE.locale)
    const suite = s === null ? 'Veja na aplicação se ainda falta pagar alguma coisa.'
      : s.reste === null && s.frais === null ? 'Não falta pagar nada pelos alunos deste pagamento.'
      : [s.reste === null ? null : s.date === null ? `Falta pagar ${s.reste}.`
          : `Falta pagar ${s.reste}, o mais tardar até ${s.date}. Depois desse dia, o acesso às aulas fica suspenso até ao pagamento.`,
        s.frais === null ? null : `A família deve ainda ${s.frais}.`].filter((x) => x !== null).join(' ')
    return avis(d, 'O seu pagamento está verificado', 'O seu pagamento está verificado',
      `A direção verificou o seu pagamento. ${suite}`,
      'Abrir a aplicação', '/tuteur/foyer/recharge')
  },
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
      'Abrir a aplicação', '/tuteur/compte/paiements')
  },
  litige_ouvert: (d) => {
    const m = montantLisible(d, PAROLE.locale)
    return avis(d, 'Um pagamento está contestado junto do banco', 'Um pagamento está contestado',
      m === null ? 'Um pagamento está contestado junto do banco. Durante a análise, os alunos em causa não têm acesso às sessões. Os livros continuam abertos. Se for um erro, escreva-nos.'
        : `Um pagamento de ${m} está contestado junto do banco. Durante a análise, os alunos em causa não têm acesso às sessões. Os livros continuam abertos. Se for um erro, escreva-nos.`,
      'Abrir a aplicação', '/tuteur/compte/paiements')
  },
  litige_clos: (d) => {
    const f = montantLisible({ montant_mineur: d.frais_mineur, devise: d.devise }, PAROLE.locale)
    return avis(d, 'A contestação está encerrada', 'A contestação está encerrada',
      d.issue === 'gagne' && d.a_verifier === true ? 'O banco deu razão à academia: o dinheiro deste pagamento voltou para nós e o acesso às aulas está de novo aberto.'
        : d.issue === 'gagne' ? 'O banco deu razão à academia: o pagamento é restabelecido e o acesso volta assim que o mês estiver novamente pago.'
        : f === null ? 'O banco deu-lhe razão: o pagamento é tratado como um reembolso total. As despesas da contestação são acrescentadas ao saldo da família.'
        : `O banco deu-lhe razão: o pagamento é tratado como um reembolso total. As despesas da contestação (${f}) são acrescentadas ao saldo da família.`,
      'Abrir a aplicação', '/tuteur/compte/paiements')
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
      { type: 'texte', texte: 'O que se segue:\n1. A direção analisa o seu processo.\n2. Se o seu processo for aceite, receberá um e-mail. A academia só chama para a entrevista por vídeo, «Vamos conhecer-nos», as pessoas de que precisa; escolherá então o seu momento na aplicação.\n3. Pode acompanhar a sua candidatura a qualquer momento na aplicação, separador «Dossier».' },
      { type: 'texte', texte: 'Entretanto, leia o guia do professor: a remuneração, as horas, a espera por uma turma e as nossas regras. Responde à maioria das perguntas.' },
      { type: 'bouton', libelle: GUIDE_PT.libelle, href: GUIDE },
      { type: 'texte', texte: 'Uma pergunta ou uma dificuldade? Escreva à direção a partir do separador «Messages» da aplicação.' },
      { type: 'texte', texte: 'Não há nada a pagar, em nenhuma etapa.' },
      { type: 'note', texte: 'O guia abre-se na aplicação, depois de iniciar sessão com este endereço.' },
    ],
  }),
  // COURRIELS-SANS-GOOGLE (directeur, 11/12/2026) : les 22 modeles qui manquaient en portugais (ils partaient en
  // anglais depuis R-09, traduits du francais avant). Ecrits a la main, memes liens, memes variables, memes blocs que
  // modeles_en.ts et modeles_fr.ts (`modeles_parite_test.ts`).
  // H4-BIS (directeur, 18/12/2026 : « aucun entretien n'est promis ») : le dossier est accepte ; sans moment
  // d'entretien vraiment ouvert, le resume de la verite (deux phrases, sans promesse ni delai) et « Lire la suite »,
  // qui ouvre la candidature ou le texte entier se lit ; avec un moment ouvert, l'invitation a le choisir.
  retenu_entretien: (d) => d.creneauxOuverts === true
    ? avis(d, 'O seu processo foi aceite', 'O seu processo foi aceite',
      'A direção aceitou o seu processo e há um horário de entrevista por vídeo aberto para si. Escolha-o na aplicação: cada horário fica para a primeira pessoa que o escolher.',
      'Escolher o meu horário', '/attente/entretien')
    : avis(d, 'O seu processo foi aceite', 'O seu processo foi aceite',
      'Um processo aceite não é uma convocatória automática para entrevista: a academia só chama uma pessoa quando precisa dela. Continue com as suas ocupações.',
      'Ler mais', '/attente'),
  // H4-BIS (18/12/2026, Q7 et Q8 du directeur) : refus et pause d'un candidat enseignant, une phrase courte choisie
  // d'apres le modele du geste (jamais le motif interne), la meme que l'ecran (`recrutement.portail.modeles`).
  candidature_refusee: (d) => avis(d, 'Sobre a sua candidatura', 'A sua candidatura',
    DECISION_CANDIDAT_PT[String(d.modele ?? '')] ?? DECISION_CANDIDAT_PT.refus_general,
    'Ver a minha candidatura', '/attente'),
  candidature_en_pause: (d) => avis(d, 'A sua candidatura está em pausa', 'A sua candidatura está em pausa',
    DECISION_CANDIDAT_PT[String(d.modele ?? '')] ?? DECISION_CANDIDAT_PT.pause_general,
    'Ver a minha candidatura', '/attente'),
  admission_acceptee: (d) => {
    // H19-D (S1-3) : des eleves places dans le meme geste : le courriel dit leurs classes.
    const placee = admissionPlacee(d, ADMISSION_PLACEE_PT, PRECISIONS_PT, avis,
      'O seu pedido foi aceite', 'Boas-vindas à Rewayah Academy')
    if (placee) return placee
    const c = avis(d, 'O seu pedido foi aceite', 'Boas-vindas à Rewayah Academy',
      'A direção aceitou o seu pedido. O seu espaço está aberto. Eis o que se segue:',
      'Escolher um horário', '/')
    c.blocs.splice(2, 0,
      { type: 'texte', texte: '1. Escolha um horário na aplicação, entre os que estão abertos.' },
      { type: 'texte', texte: '2. Avisamos assim que a sua turma estiver pronta.' },
      { type: 'texte', texte: '3. O primeiro pagamento faz-se no início, antes da primeira aula.' })
    return c
  },
  admission_reprise: (d) => avis(d, 'A direção volta a analisar o seu pedido', 'O seu pedido',
    d.cas === 'refus'
      ? 'A direção volta a analisar o seu pedido, que tinha recusado. Escrevemos-lhe assim que houver uma nova resposta.'
      : 'A direção volta a analisar o seu pedido. O seu espaço fica fechado durante esta análise. Escrevemos-lhe assim que houver uma nova resposta.',
    'Ver o meu pedido', '/attente'),
  horaire_ouvert: (d) => avis(d, 'Abriu-se um horário', 'Abriu-se um horário',
    'Está aberto um horário que corresponde ao seu pedido. Entre na aplicação para o consultar e escolher.',
    'Escolher um horário', '/'),
  entretien_creneau_ouvert: (d) => avis(d, 'Abriu-se um horário de entrevista', 'Vamos conhecer-nos',
    'Acaba de abrir-se para si um horário de entrevista por vídeo. Escolha na aplicação o que lhe convém: cada horário fica para a primeira pessoa que o escolher.',
    'Escolher o meu horário', '/attente/entretien'),
  invitation_enseignant: (d) => {
    const code = typeof d.code === 'string' && /^[A-Z0-9]{4}-[A-Z0-9]{4}-[A-Z0-9]{4}$/.test(d.code) ? d.code : null
    const fin = dateLongue(d.expire_le, PAROLE.locale)
    const lien = `${APP}/#/connexion?mode=creer&invitation=1${code ? `&code=${code}` : ''}`
    return {
      sujet: 'O seu convite para ensinar na Rewayah Academy',
      apercu: 'A direção envia-lhe um convite para criar a sua conta de professor.',
      titre: 'Tem um convite para ensinar na Rewayah Academy',
      blocs: [
        { type: 'texte', texte: bonjour(d, PAROLE) },
        { type: 'texte', texte: 'A direção da Rewayah Academy envia-lhe um convite para criar a sua conta de professor.' },
        ...(code ? [{ type: 'texte', texte: 'O seu código de convite:' } as const, { type: 'code', code } as const] : []),
        { type: 'bouton', libelle: 'Criar a minha conta de professor', href: lien },
        { type: 'texte', texte: 'Crie a sua conta com este endereço de e-mail: o código só funciona com ele. Se o botão não abrir, vá a app.rewayahacademy.com, escolha a opção do código de convite e copie o código.' },
        { type: 'note', texte: (fin ? `O convite é válido até ${fin} e só pode ser usado uma vez. ` : 'O convite só pode ser usado uma vez. ') + 'Nada a pagar, em nenhuma fase. Se não esperava este convite, ignore esta mensagem.' },
      ],
    }
  },
  invitation_candidat_importe: (d) => {
    const code = typeof d.code === 'string' && /^[A-Z0-9]{4}-[A-Z0-9]{4}-[A-Z0-9]{4}$/.test(d.code) ? d.code : null
    const fin = dateLongue(d.expire_le, PAROLE.locale)
    const promesse = d.variante === 'A'
    const lien = `${APP}/#/connexion?mode=creer&invitation=1${code ? `&code=${code}` : ''}`
    const sujet = 'O seu convite pessoal para se juntar à Rewayah Academy'
    return {
      sujet,
      apercu: promesse
        ? 'Como prometido, eis a sua ligação pessoal para continuar a sua candidatura na aplicação.'
        : 'Eis a sua ligação pessoal para continuar a sua candidatura na aplicação.',
      titre: sujet,
      lettre: true,
      blocs: [
        { type: 'texte', texte: 'Assalamu alaykum wa rahmatullah,' },
        { type: 'texte', texte: promesse
          ? 'No fim de outubro, prometemos-lhe um e-mail pessoal. Aqui está.'
          : 'Obrigado por ter preenchido o nosso formulário para ensinar o Alcorão na Rewayah Academy.' },
        { type: 'texte', texte: 'Propomos-lhe continuar a sua candidatura na aplicação Rewayah. Tudo se passa num só lugar, ao seu ritmo:' },
        { type: 'texte', texte: '1. Crie a sua conta com o botão abaixo. As suas respostas ao formulário já lá estão à sua espera: não tem nada a voltar a escrever.\n' +
          '2. Complete a sua candidatura: leia e aceite os nossos compromissos, acrescente a sua fotografia e o seu documento de identificação.\n' +
          '3. Depois escolha, na aplicação, o horário da nossa entrevista por vídeo, «Vamos conhecer-nos».' },
        { type: 'bouton', libelle: 'Continuar a minha candidatura', href: lien },
        ...(code ? [{ type: 'texte', texte: 'O seu código pessoal:' } as const, { type: 'code', code } as const] : []),
        { type: 'texte', texte: 'Crie a sua conta com este endereço de e-mail: o código só funciona com ele. Se o botão não abrir, vá a app.rewayahacademy.com, escolha a opção do código de convite e copie o código.' },
        { type: 'texte', texte: 'Não há nada a pagar, em nenhuma fase: ensinar na Rewayah Academy é um trabalho remunerado.' },
        { type: 'note', texte: (fin ? `Este convite é válido até ${fin} e só pode ser usado uma vez. ` : 'Este convite só pode ser usado uma vez. ') +
          'Se já não deseja ensinar connosco, basta um clique na ligação no fundo desta mensagem, sem precisar de explicar.' },
        { type: 'texte', texte: promesse
          ? 'Que Allah recompense a sua paciência.'
          : 'Que Allah recompense a sua iniciativa.' },
        { type: 'texte', texte: 'A direção\nRewayah Academy' },
      ],
    }
  },
  admission_recue: (d) => avis(d, 'Recebemos o seu pedido', 'O seu pedido está em curso',
    'Recebemos o seu pedido. A direção lê cada pedido antes de abrir uma conta. Não tem nada a enviar: escrevemos-lhe para este endereço assim que a direção tiver respondido.',
    'Ver o meu pedido', '/attente'),
  admission_refusee: (d) => avis(d, 'Não podemos dar seguimento', 'O seu pedido',
    REFUS_ADMISSION[String(d.modele ?? '')] ?? REFUS_ADMISSION.refus_general,
    'Ver o meu pedido', '/attente'),
  admission_precisions: (d) => {
    const c = avis(d, 'Falta-nos uma informação', 'Falta-nos uma informação',
      'Para analisar o seu pedido, a direção precisa de um esclarecimento:',
      'Ver o meu pedido', '/attente')
    c.blocs.splice(2, 0, { type: 'texte', texte: String(d.precisions ?? '') })
    return c
  },
  compte_enseignant_valide: (d) => avis(d, 'Boas-vindas à equipa', 'Boas-vindas à equipa',
    'A direção dá-lhe as boas-vindas à equipa. Entre na aplicação: falta configurar os seus dados de recebimento, as suas disponibilidades e a sua fotografia pública. As suas turmas aparecerão lá assim que a direção lhe confiar uma. Quando uma turma precisar de um substituto, a oferta aparece na aplicação: consulte-a regularmente e responda depressa.',
    'Entrar na aplicação', '/'),
  coordonnees_versement_changees: (d) => avis(d, 'Os seus dados de recebimento mudaram', 'Dados de recebimento alterados',
    'Os dados para onde a sua remuneração é paga acabam de ser alterados a partir da sua conta. Serão usados depois de a direção os validar. Se não foi você, escreva de imediato à direção.',
    'Ver os meus dados', '/compte/paiements-recus'),
  coordonnees_versement_validees: (d) => avis(d, 'Os seus dados de recebimento estão validados', 'Dados de recebimento validados',
    'A direção validou os seus dados de recebimento. A sua próxima remuneração será paga para lá. Se não reconhece estes dados, escreva de imediato à direção.',
    'Ver os meus dados', '/compte/paiements-recus'),
  entretien_reserve: (d) => {
    const quand = quandSeance(d, PAROLE.locale, PRECISIONS_PT.a)
    return avis(d, 'A sua entrevista está marcada', 'A sua entrevista está marcada',
      (quand ? `A sua entrevista com a direção está marcada para ${quand}.` : 'A sua entrevista com a direção está marcada. O dia e a hora estão na aplicação.')
        + ' Na altura, entre na entrevista a partir da aplicação.',
      'Ver a minha entrevista', '/attente/entretien')
  },
  entretien_rappel: (d) => {
    const quand = quandSeance(d, PAROLE.locale, PRECISIONS_PT.a)
    const bientot = d.sorte === 'quinze'
    return avis(d, bientot ? 'A sua entrevista começa dentro de 15 minutos' : 'A sua entrevista é amanhã',
      bientot ? 'A sua entrevista começa em breve' : 'A sua entrevista é amanhã',
      (bientot ? 'A sua entrevista com a direção começa dentro de 15 minutos.' : `A sua entrevista com a direção é amanhã${quand ? `, ${quand}` : ''}.`)
        + ' Entre a partir da aplicação, num lugar calmo, com a câmara e o microfone prontos.',
      bientot ? 'Entrar na entrevista' : 'Ver a minha entrevista', '/attente/entretien')
  },
  entretien_rappel_direction: (d) => {
    const quand = quandSeance(d, PAROLE.locale, PRECISIONS_PT.a)
    return avis(d, 'Uma entrevista começa dentro de 15 minutos', 'Uma entrevista começa dentro de 15 minutos',
      `Conduz uma entrevista que começa dentro de 15 minutos${quand ? `, ${quand}` : ''}. Entre a partir da ficha da candidatura.`,
      ouvreUnDossier(d, '/admin/personnes/candidatures') ? 'Ver a candidatura' : 'Ver as candidaturas',
      '/admin/personnes/candidatures')
  },
  message_candidat_recu: (d) => avis(d, 'Um candidato escreveu-lhe', 'Um candidato escreveu-lhe',
    'Um candidato escreveu à direção sobre a sua candidatura. Leia a mensagem e responda a partir da aplicação.',
    'Ler a mensagem', '/admin/operations/communications/messages'),
  entretien_tenu: (d) => avis(d, 'Obrigado por esta entrevista', 'Obrigado por esta entrevista',
    'A sua entrevista realizou-se. A direção analisa a sua candidatura e escreve-lhe o que se segue na aplicação.',
    'Ver a minha candidatura', '/attente/entretien'),
  entretien_a_replanifier: (d) => avis(d, 'Escolha outro momento para a sua entrevista', 'Escolha outro momento',
    'A sua entrevista não se realizou. Escolha outro momento na aplicação.',
    'Escolher um momento', '/attente/entretien'),
  invitation_associe: (d) => {
    const code = typeof d.code === 'string' && /^[A-Z0-9]{4}-[A-Z0-9]{4}-[A-Z0-9]{4}$/.test(d.code) ? d.code : null
    const fin = dateLongue(d.expire_le, PAROLE.locale)
    const lien = `${APP}/#/connexion?mode=creer&invitation=1${code ? `&code=${code}` : ''}`
    return {
      sujet: 'O seu convite para se juntar à equipa da Rewayah Academy',
      apercu: 'A direção envia-lhe um convite para criar a sua conta na equipa.',
      titre: 'Tem um convite para se juntar à equipa da Rewayah Academy',
      blocs: [
        { type: 'texte', texte: bonjour(d, PAROLE) },
        { type: 'texte', texte: 'A direção da Rewayah Academy envia-lhe um convite para criar a sua conta e juntar-se à equipa.' },
        ...(code ? [{ type: 'texte', texte: 'O seu código de convite:' } as const, { type: 'code', code } as const] : []),
        { type: 'bouton', libelle: 'Criar a minha conta', href: lien },
        { type: 'texte', texte: 'Crie a sua conta com este endereço de e-mail: o código só funciona com ele. Se o botão não abrir, vá a app.rewayahacademy.com, escolha a opção do código de convite e copie o código.' },
        { type: 'note', texte: (fin ? `O convite é válido até ${fin} e só pode ser usado uma vez. ` : 'O convite só pode ser usado uma vez. ') + 'Se não esperava este convite, ignore esta mensagem.' },
      ],
    }
  },
  invitation_famille_importee: (d) => ({
    sujet: 'O seu espaço na Rewayah Academy está à sua espera',
    apercu: 'A sua inscrição já está na aplicação: inicie sessão com este endereço de e-mail.',
    titre: 'A sua inscrição já está na aplicação',
    blocs: [
      { type: 'texte', texte: bonjour(d, PAROLE) },
      { type: 'texte', texte: 'A sua família já está inscrita na Rewayah Academy. O que se segue passa-se na aplicação: a direção já registou lá a sua família.' },
      { type: 'texte', texte: 'Inicie sessão com este endereço de e-mail: encontrará o seu agregado familiar sem ter de voltar a escrever nada.' },
      { type: 'bouton', libelle: 'Abrir o meu espaço', href: `${APP}/#/connexion` },
      { type: 'note', texte: 'Nunca lhe pediremos uma palavra-passe nem um pagamento por mensagem. A ligação conduz ao nosso endereço oficial, app.rewayahacademy.com. Se não conhece a Rewayah Academy, ignore esta mensagem.' },
    ],
  }),
  attente_candidat: () => {
    const sujet = 'A sua candidatura para ensinar na Rewayah Academy: em que ponto estamos'
    const accroche = 'Preencheu o nosso formulário para ensinar o Alcorão na Rewayah Academy. Obrigado pela sua confiança: devemos-lhe uma resposta clara.'
    return {
      sujet,
      apercu: accroche,
      titre: sujet,
      lettre: true,
      blocs: [
        { type: 'texte', texte: 'Assalamu alaykum wa rahmatullah,' },
        { type: 'texte', texte: accroche },
        { type: 'texte', texte: 'Quase seiscentas pessoas responderam. Lemos cada candidatura uma a uma, e só abrimos turmas com professores que conhecemos. Isto leva tempo, e preferimos dar-lhe esse tempo a fazer mal.' },
        { type: 'texte', texte: 'O que vai acontecer:' },
        { type: 'texte', texte: '1. Dentro de três semanas, receberá um e-mail pessoal nosso, em todos os casos.\n' +
          '2. Se o seu perfil corresponder às nossas necessidades atuais, esse e-mail terá um convite para criar a sua conta na aplicação Rewayah e, depois, uma entrevista por vídeo com a direção.\n' +
          '3. Se, por agora, não for o caso, também lho diremos, e guardaremos a sua candidatura para as próximas aberturas, a menos que prefira que a apaguemos.' },
        { type: 'texte', texte: 'Não há nada a pagar, nem hoje nem mais tarde: ensinar na Rewayah Academy é um trabalho remunerado, nunca uma formação paga.' },
        { type: 'texte', texte: 'Hoje não tem nada a fazer. Não é preciso escrever-nos a perguntar pelo seu processo: voltaremos a escrever-lhe, para este endereço.' },
        { type: 'texte', texte: 'Se já não deseja ensinar connosco, basta um clique na ligação no fundo desta mensagem, sem precisar de dar uma razão.' },
        { type: 'texte', texte: 'Que Allah recompense o seu esforço.' },
        { type: 'texte', texte: 'A direção\nRewayah Academy' },
      ],
    }
  },
  message_libre: (d) => libre(d, PAROLE.sujetLibre),
  nouvelles: (d) => libre(d, PAROLE.sujetLibre),
}

export const PORTUGAIS: LangueEcrite = {
  modeles: MODELES,
  raisons: RAISON,
  desinscription: 'Deixar de receber estes e-mails',
  guide: GUIDE_PT,
  installer: INSTALLER_PT,
  ecritEn: (n) => n ? `Esta mensagem foi escrita em ${n}; é-lhe enviada tal como foi escrita.` : 'Esta mensagem é-lhe enviada tal como foi escrita, na sua língua original.',
}
