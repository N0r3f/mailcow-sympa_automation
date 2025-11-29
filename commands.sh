#!/bin/bash
# commands.sh - Déclaration des commandes et menus pour le framework TUI mailcow

MAIN_MENU_ITEMS=(
  "Installation|Installation complète de mailcow et dépendances"
  "Gestion Service|Démarrer, arrêter, redémarrer le service"
  "Migration|Migration depuis un serveur existant"
  "Maintenance|Sauvegardes, mises à jour, nettoyage"
  "Monitoring|Statut, logs, santé des conteneurs"
  "Configuration|Modifier la configuration mailcow"
  "Sympa|Gestion des listes de diffusion Sympa"
  "Aide|Afficher l'aide intégrée"
  "Quitter|Quitter le framework"
)

INSTALL_MENU_ITEMS=(
  "Vérifier Prérequis|Vérifier les prérequis système"
  "Installer Dépendances|Installer Docker, Docker Compose et outils"
  "Installer Mailcow|Télécharger et installer mailcow-dockerized"
  "Configurer Mailcow|Générer et configurer mailcow.conf"
  "Démarrer Mailcow|Démarrer les services mailcow"
  "Retour|Retour au menu principal"
)

SERVICE_MENU_ITEMS=(
  "Statut|Afficher le statut des conteneurs"
  "Démarrer|Démarrer tous les services mailcow"
  "Arrêter|Arrêter tous les services mailcow"
  "Redémarrer|Redémarrer tous les services mailcow"
  "Logs|Afficher les logs en temps réel"
  "Retour|Retour au menu principal"
)

MIGRATION_MENU_ITEMS=(
  "Préparer Migration|Collecter les informations de l'ancien serveur"
  "Sauvegarder Source|Créer une sauvegarde complète du serveur source"
  "Transférer Données|Transférer les sauvegardes vers le nouveau serveur"
  "Restaurer Données|Restaurer les données sur le nouveau serveur"
  "Valider Migration|Tester et valider la migration"
  "Retour|Retour au menu principal"
)

MAINTENANCE_MENU_ITEMS=(
  "Sauvegarder|Créer une sauvegarde complète"
  "Restaurer|Restaurer depuis une sauvegarde"
  "Mettre à Jour|Mettre à jour mailcow vers la dernière version"
  "Nettoyer Logs|Nettoyer les anciens logs"
  "Vérifier Espace|Vérifier l'espace disque disponible"
  "Retour|Retour au menu principal"
)

MONITORING_MENU_ITEMS=(
  "Statut Conteneurs|Statut détaillé de tous les conteneurs"
  "Logs Nginx|Logs du serveur web"
  "Logs Postfix|Logs du serveur SMTP"
  "Logs Dovecot|Logs du serveur IMAP/POP3"
  "Santé Système|Utilisation CPU, RAM, disque"
  "Retour|Retour au menu principal"
)

SYMPA_MENU_ITEMS=(
  "Vérifier Installation|Vérifier si Sympa est installé et configuré"
  "Créer Liste|Créer une nouvelle liste de diffusion"
  "Lister Listes|Afficher toutes les listes de diffusion"
  "Gérer Abonnés|Ajouter, retirer ou lister les abonnés d'une liste"
  "Configurer Liste|Modifier la configuration d'une liste"
  "Gérer Propriétaires|Gérer les propriétaires d'une liste"
  "Gérer Modérateurs|Gérer les modérateurs d'une liste"
  "Archives|Consulter et gérer les archives d'une liste"
  "Statistiques|Afficher les statistiques d'une liste"
  "Synchroniser|Synchroniser les données Sympa"
  "Vérifier Configuration|Vérifier la configuration Sympa"
  "Retour|Retour au menu principal"
)
