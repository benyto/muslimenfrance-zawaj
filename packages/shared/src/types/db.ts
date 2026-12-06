export type Json =
  | string
  | number
  | boolean
  | null
  | { [key: string]: Json | undefined }
  | Json[]

export type Database = {
  // Allows to automatically instantiate createClient with right options
  // instead of createClient<Database, { PostgrestVersion: 'XX' }>(URL, KEY)
  __InternalSupabase: {
    PostgrestVersion: "14.15"
  }
  graphql_public: {
    Tables: {
      [_ in never]: never
    }
    Views: {
      [_ in never]: never
    }
    Functions: {
      graphql: {
        Args: {
          extensions?: Json
          operationName?: string
          query?: string
          variables?: Json
        }
        Returns: Json
      }
    }
    Enums: {
      [_ in never]: never
    }
    CompositeTypes: {
      [_ in never]: never
    }
  }
  public: {
    Tables: {
      admin_audit_log: {
        Row: {
          action: string
          admin_user_id: string | null
          after: Json | null
          before: Json | null
          created_at: string
          id: string
          ip_address: unknown
          target_id: string
          target_type: string
        }
        Insert: {
          action: string
          admin_user_id?: string | null
          after?: Json | null
          before?: Json | null
          created_at?: string
          id?: string
          ip_address?: unknown
          target_id: string
          target_type: string
        }
        Update: {
          action?: string
          admin_user_id?: string | null
          after?: Json | null
          before?: Json | null
          created_at?: string
          id?: string
          ip_address?: unknown
          target_id?: string
          target_type?: string
        }
        Relationships: []
      }
      communes_fr: {
        Row: {
          academie_code: string | null
          academie_nom: string | null
          altitude_maximale: number | null
          altitude_minimale: number | null
          altitude_moyenne: number | null
          canton_code: string | null
          canton_nom: string | null
          code_insee: string
          code_insee_centre_zone_emploi: string | null
          code_postal: string | null
          code_unite_urbaine: string | null
          codes_postaux: string | null
          csv_index: number | null
          densite: number | null
          dep_code: string | null
          dep_nom: string | null
          epci_code: string | null
          epci_nom: string | null
          gentile: string | null
          grille_densite: string | null
          grille_densite_texte: string | null
          latitude_centre: number | null
          latitude_mairie: number | null
          longitude_centre: number | null
          longitude_mairie: number | null
          niveau_equipements_services: number | null
          niveau_equipements_services_texte: string | null
          nom_a: string | null
          nom_de: string | null
          nom_sans_accent: string | null
          nom_sans_pronom: string | null
          nom_standard: string | null
          nom_standard_majuscule: string | null
          nom_unite_urbaine: string | null
          population: number | null
          reg_code: string | null
          reg_nom: string | null
          statut_commune_unite_urbaine: string | null
          superficie_hectare: number | null
          superficie_km2: number | null
          taille_unite_urbaine: number | null
          type_commune_unite_urbaine: string | null
          typecom: string | null
          typecom_texte: string | null
          url_villedereve: string | null
          url_wikipedia: string | null
          zone_emploi: string | null
        }
        Insert: {
          academie_code?: string | null
          academie_nom?: string | null
          altitude_maximale?: number | null
          altitude_minimale?: number | null
          altitude_moyenne?: number | null
          canton_code?: string | null
          canton_nom?: string | null
          code_insee: string
          code_insee_centre_zone_emploi?: string | null
          code_postal?: string | null
          code_unite_urbaine?: string | null
          codes_postaux?: string | null
          csv_index?: number | null
          densite?: number | null
          dep_code?: string | null
          dep_nom?: string | null
          epci_code?: string | null
          epci_nom?: string | null
          gentile?: string | null
          grille_densite?: string | null
          grille_densite_texte?: string | null
          latitude_centre?: number | null
          latitude_mairie?: number | null
          longitude_centre?: number | null
          longitude_mairie?: number | null
          niveau_equipements_services?: number | null
          niveau_equipements_services_texte?: string | null
          nom_a?: string | null
          nom_de?: string | null
          nom_sans_accent?: string | null
          nom_sans_pronom?: string | null
          nom_standard?: string | null
          nom_standard_majuscule?: string | null
          nom_unite_urbaine?: string | null
          population?: number | null
          reg_code?: string | null
          reg_nom?: string | null
          statut_commune_unite_urbaine?: string | null
          superficie_hectare?: number | null
          superficie_km2?: number | null
          taille_unite_urbaine?: number | null
          type_commune_unite_urbaine?: string | null
          typecom?: string | null
          typecom_texte?: string | null
          url_villedereve?: string | null
          url_wikipedia?: string | null
          zone_emploi?: string | null
        }
        Update: {
          academie_code?: string | null
          academie_nom?: string | null
          altitude_maximale?: number | null
          altitude_minimale?: number | null
          altitude_moyenne?: number | null
          canton_code?: string | null
          canton_nom?: string | null
          code_insee?: string
          code_insee_centre_zone_emploi?: string | null
          code_postal?: string | null
          code_unite_urbaine?: string | null
          codes_postaux?: string | null
          csv_index?: number | null
          densite?: number | null
          dep_code?: string | null
          dep_nom?: string | null
          epci_code?: string | null
          epci_nom?: string | null
          gentile?: string | null
          grille_densite?: string | null
          grille_densite_texte?: string | null
          latitude_centre?: number | null
          latitude_mairie?: number | null
          longitude_centre?: number | null
          longitude_mairie?: number | null
          niveau_equipements_services?: number | null
          niveau_equipements_services_texte?: string | null
          nom_a?: string | null
          nom_de?: string | null
          nom_sans_accent?: string | null
          nom_sans_pronom?: string | null
          nom_standard?: string | null
          nom_standard_majuscule?: string | null
          nom_unite_urbaine?: string | null
          population?: number | null
          reg_code?: string | null
          reg_nom?: string | null
          statut_commune_unite_urbaine?: string | null
          superficie_hectare?: number | null
          superficie_km2?: number | null
          taille_unite_urbaine?: number | null
          type_commune_unite_urbaine?: string | null
          typecom?: string | null
          typecom_texte?: string | null
          url_villedereve?: string | null
          url_wikipedia?: string | null
          zone_emploi?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "communes_fr_dep_code_fkey"
            columns: ["dep_code"]
            isOneToOne: false
            referencedRelation: "departments"
            referencedColumns: ["code"]
          },
        ]
      }
      conversations: {
        Row: {
          created_at: string
          id: string
          last_message_at: string
          last_message_content: string | null
          last_message_sender_profile_id: string | null
          profile1_id: string
          profile2_id: string
          updated_at: string
        }
        Insert: {
          created_at?: string
          id?: string
          last_message_at?: string
          last_message_content?: string | null
          last_message_sender_profile_id?: string | null
          profile1_id: string
          profile2_id: string
          updated_at?: string
        }
        Update: {
          created_at?: string
          id?: string
          last_message_at?: string
          last_message_content?: string | null
          last_message_sender_profile_id?: string | null
          profile1_id?: string
          profile2_id?: string
          updated_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "conversations_last_message_sender_profile_id_fkey"
            columns: ["last_message_sender_profile_id"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "conversations_profile1_id_fkey"
            columns: ["profile1_id"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "conversations_profile2_id_fkey"
            columns: ["profile2_id"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
        ]
      }
      departments: {
        Row: {
          code: string
          name: string
          region_code: string
          slug: string
        }
        Insert: {
          code: string
          name: string
          region_code: string
          slug: string
        }
        Update: {
          code?: string
          name?: string
          region_code?: string
          slug?: string
        }
        Relationships: [
          {
            foreignKeyName: "departments_region_code_fkey"
            columns: ["region_code"]
            isOneToOne: false
            referencedRelation: "regions"
            referencedColumns: ["code"]
          },
        ]
      }
      gdpr_requests: {
        Row: {
          completed_at: string | null
          id: string
          request_type: string
          requested_at: string
          status: string
          user_id: string
        }
        Insert: {
          completed_at?: string | null
          id?: string
          request_type: string
          requested_at?: string
          status?: string
          user_id: string
        }
        Update: {
          completed_at?: string | null
          id?: string
          request_type?: string
          requested_at?: string
          status?: string
          user_id?: string
        }
        Relationships: []
      }
      message_email_claims: {
        Row: {
          conversation_id: string
          last_sent_at: string
          recipient_profile_id: string
        }
        Insert: {
          conversation_id: string
          last_sent_at: string
          recipient_profile_id: string
        }
        Update: {
          conversation_id?: string
          last_sent_at?: string
          recipient_profile_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "message_email_claims_conversation_id_fkey"
            columns: ["conversation_id"]
            isOneToOne: false
            referencedRelation: "conversations"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "message_email_claims_recipient_profile_id_fkey"
            columns: ["recipient_profile_id"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
        ]
      }
      messages: {
        Row: {
          content: string
          conversation_id: string
          created_at: string
          id: string
          is_read: boolean
          recipient_profile_id: string
          sender_profile_id: string
          updated_at: string
        }
        Insert: {
          content: string
          conversation_id: string
          created_at?: string
          id?: string
          is_read?: boolean
          recipient_profile_id: string
          sender_profile_id: string
          updated_at?: string
        }
        Update: {
          content?: string
          conversation_id?: string
          created_at?: string
          id?: string
          is_read?: boolean
          recipient_profile_id?: string
          sender_profile_id?: string
          updated_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "messages_conversation_id_fkey"
            columns: ["conversation_id"]
            isOneToOne: false
            referencedRelation: "conversations"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "messages_recipient_profile_id_fkey"
            columns: ["recipient_profile_id"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "messages_sender_profile_id_fkey"
            columns: ["sender_profile_id"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
        ]
      }
      photo_access: {
        Row: {
          created_at: string
          id: string
          owner_profile_id: string
          status: string
          updated_at: string
          viewer_profile_id: string
        }
        Insert: {
          created_at?: string
          id?: string
          owner_profile_id: string
          status: string
          updated_at?: string
          viewer_profile_id: string
        }
        Update: {
          created_at?: string
          id?: string
          owner_profile_id?: string
          status?: string
          updated_at?: string
          viewer_profile_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "photo_access_owner_profile_id_fkey"
            columns: ["owner_profile_id"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "photo_access_viewer_profile_id_fkey"
            columns: ["viewer_profile_id"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
        ]
      }
      profile_favorites: {
        Row: {
          created_at: string
          favorited_profile_id: string
          id: string
          profile_id: string
        }
        Insert: {
          created_at?: string
          favorited_profile_id: string
          id?: string
          profile_id: string
        }
        Update: {
          created_at?: string
          favorited_profile_id?: string
          id?: string
          profile_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "profile_favorites_favorited_profile_id_fkey"
            columns: ["favorited_profile_id"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "profile_favorites_profile_id_fkey"
            columns: ["profile_id"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
        ]
      }
      profile_ignores: {
        Row: {
          created_at: string
          id: string
          ignored_profile_id: string
          ignorer_profile_id: string
        }
        Insert: {
          created_at?: string
          id?: string
          ignored_profile_id: string
          ignorer_profile_id: string
        }
        Update: {
          created_at?: string
          id?: string
          ignored_profile_id?: string
          ignorer_profile_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "profile_ignores_ignored_profile_id_fkey"
            columns: ["ignored_profile_id"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "profile_ignores_ignorer_profile_id_fkey"
            columns: ["ignorer_profile_id"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
        ]
      }
      profile_photos: {
        Row: {
          created_at: string
          id: string
          moderated_at: string | null
          moderated_by: string | null
          moderation_status: string
          position: number
          profile_id: string
          storage_key: string
          visibility: string
        }
        Insert: {
          created_at?: string
          id?: string
          moderated_at?: string | null
          moderated_by?: string | null
          moderation_status?: string
          position?: number
          profile_id: string
          storage_key: string
          visibility?: string
        }
        Update: {
          created_at?: string
          id?: string
          moderated_at?: string | null
          moderated_by?: string | null
          moderation_status?: string
          position?: number
          profile_id?: string
          storage_key?: string
          visibility?: string
        }
        Relationships: [
          {
            foreignKeyName: "profile_photos_profile_id_fkey"
            columns: ["profile_id"]
            isOneToOne: false
            referencedRelation: "profiles"
            referencedColumns: ["id"]
          },
        ]
      }
      profiles: {
        Row: {
          bio: string | null
          bio_pending: string | null
          birthdate: string
          body_type: string | null
          commune_insee_code: string | null
          created_at: string
          deleted_at: string | null
          drinker: string | null
          education_level: string | null
          email_new_message_cooldown_minutes: number
          email_new_message_notifications: boolean
          employment_status: string | null
          ethnicity: string | null
          eye_color: string | null
          gender: string
          hair_color: string | null
          has_children: boolean | null
          height: number | null
          id: string
          income_range: string | null
          interests: string[]
          languages_spoken: string[]
          last_seen_at: string | null
          looking_for: string | null
          looking_for_pending: string | null
          moderated_at: string | null
          moderated_by: string | null
          moderation_notes: string | null
          moderation_status: string
          nickname: string
          occupation: string | null
          origin_country_codes: string[]
          origin_country_code: string | null
          relationship_goal: string | null
          religion: string | null
          religiosity_level: string | null
          show_online_status: boolean
          smoker: string | null
          special_category_consent: boolean
          special_category_consent_at: string | null
          special_category_consent_version: string | null
          text_review_version: number
          updated_at: string
          user_id: string
          wants_children: string | null
          weight: number | null
        }
        Insert: {
          bio?: string | null
          bio_pending?: string | null
          birthdate: string
          body_type?: string | null
          commune_insee_code?: string | null
          created_at?: string
          deleted_at?: string | null
          drinker?: string | null
          education_level?: string | null
          email_new_message_cooldown_minutes?: number
          email_new_message_notifications?: boolean
          employment_status?: string | null
          ethnicity?: string | null
          eye_color?: string | null
          gender: string
          hair_color?: string | null
          has_children?: boolean | null
          height?: number | null
          id?: string
          income_range?: string | null
          interests?: string[]
          languages_spoken?: string[]
          last_seen_at?: string | null
          looking_for?: string | null
          looking_for_pending?: string | null
          moderated_at?: string | null
          moderated_by?: string | null
          moderation_notes?: string | null
          moderation_status?: string
          nickname: string
          occupation?: string | null
          origin_country_codes?: string[]
          origin_country_code?: string | null
          relationship_goal?: string | null
          religion?: string | null
          religiosity_level?: string | null
          show_online_status?: boolean
          smoker?: string | null
          special_category_consent?: boolean
          special_category_consent_at?: string | null
          special_category_consent_version?: string | null
          text_review_version?: number
          updated_at?: string
          user_id: string
          wants_children?: string | null
          weight?: number | null
        }
        Update: {
          bio?: string | null
          bio_pending?: string | null
          birthdate?: string
          body_type?: string | null
          commune_insee_code?: string | null
          created_at?: string
          deleted_at?: string | null
          drinker?: string | null
          education_level?: string | null
          email_new_message_cooldown_minutes?: number
          email_new_message_notifications?: boolean
          employment_status?: string | null
          ethnicity?: string | null
          eye_color?: string | null
          gender?: string
          hair_color?: string | null
          has_children?: boolean | null
          height?: number | null
          id?: string
          income_range?: string | null
          interests?: string[]
          languages_spoken?: string[]
          last_seen_at?: string | null
          looking_for?: string | null
          looking_for_pending?: string | null
          moderated_at?: string | null
          moderated_by?: string | null
          moderation_notes?: string | null
          moderation_status?: string
          nickname?: string
          occupation?: string | null
          origin_country_codes?: string[]
          origin_country_code?: string | null
          relationship_goal?: string | null
          religion?: string | null
          religiosity_level?: string | null
          show_online_status?: boolean
          smoker?: string | null
          special_category_consent?: boolean
          special_category_consent_at?: string | null
          special_category_consent_version?: string | null
          text_review_version?: number
          updated_at?: string
          user_id?: string
          wants_children?: string | null
          weight?: number | null
        }
        Relationships: [
          {
            foreignKeyName: "profiles_commune_insee_code_fkey"
            columns: ["commune_insee_code"]
            isOneToOne: false
            referencedRelation: "communes_fr"
            referencedColumns: ["code_insee"]
          },
        ]
      }
      regions: {
        Row: {
          code: string
          name: string
          slug: string
        }
        Insert: {
          code: string
          name: string
          slug: string
        }
        Update: {
          code?: string
          name?: string
          slug?: string
        }
        Relationships: []
      }
      reports: {
        Row: {
          admin_notes: string | null
          content_id: string
          content_type: string
          created_at: string
          description: string | null
          id: string
          reason: string
          reporter_id: string
          reviewed_at: string | null
          reviewed_by: string | null
          status: string
          updated_at: string
        }
        Insert: {
          admin_notes?: string | null
          content_id: string
          content_type: string
          created_at?: string
          description?: string | null
          id?: string
          reason: string
          reporter_id: string
          reviewed_at?: string | null
          reviewed_by?: string | null
          status?: string
          updated_at?: string
        }
        Update: {
          admin_notes?: string | null
          content_id?: string
          content_type?: string
          created_at?: string
          description?: string | null
          id?: string
          reason?: string
          reporter_id?: string
          reviewed_at?: string | null
          reviewed_by?: string | null
          status?: string
          updated_at?: string
        }
        Relationships: []
      }
      subscription_consents: {
        Row: {
          accepted_terms: boolean
          created_at: string
          id: string
          stripe_checkout_session_id: string
          subscription_product_id: string | null
          terms_version: string
          user_id: string
          waived_withdrawal: boolean
          wording_version: string
        }
        Insert: {
          accepted_terms: boolean
          created_at?: string
          id?: string
          stripe_checkout_session_id: string
          subscription_product_id?: string | null
          terms_version: string
          user_id: string
          waived_withdrawal: boolean
          wording_version: string
        }
        Update: {
          accepted_terms?: boolean
          created_at?: string
          id?: string
          stripe_checkout_session_id?: string
          subscription_product_id?: string | null
          terms_version?: string
          user_id?: string
          waived_withdrawal?: boolean
          wording_version?: string
        }
        Relationships: [
          {
            foreignKeyName: "subscription_consents_subscription_product_id_fkey"
            columns: ["subscription_product_id"]
            isOneToOne: false
            referencedRelation: "subscription_products"
            referencedColumns: ["id"]
          },
        ]
      }
      subscription_products: {
        Row: {
          audience: string
          created_at: string
          currency: string
          enabled: boolean
          id: string
          interval: string
          name: string
          price_amount: number | null
          stripe_price_id: string | null
          stripe_product_id: string | null
          trial_period_days: number
          updated_at: string
        }
        Insert: {
          audience: string
          created_at?: string
          currency?: string
          enabled?: boolean
          id?: string
          interval?: string
          name: string
          price_amount?: number | null
          stripe_price_id?: string | null
          stripe_product_id?: string | null
          trial_period_days?: number
          updated_at?: string
        }
        Update: {
          audience?: string
          created_at?: string
          currency?: string
          enabled?: boolean
          id?: string
          interval?: string
          name?: string
          price_amount?: number | null
          stripe_price_id?: string | null
          stripe_product_id?: string | null
          trial_period_days?: number
          updated_at?: string
        }
        Relationships: []
      }
      user_roles: {
        Row: {
          created_at: string
          id: string
          role: string
          user_id: string
        }
        Insert: {
          created_at?: string
          id?: string
          role: string
          user_id: string
        }
        Update: {
          created_at?: string
          id?: string
          role?: string
          user_id?: string
        }
        Relationships: []
      }
      user_subscriptions: {
        Row: {
          cancel_at_period_end: boolean
          created_at: string
          current_period_end: string | null
          current_period_start: string | null
          id: string
          status: string
          stripe_customer_id: string
          stripe_subscription_id: string
          subscription_product_id: string | null
          trial_end: string | null
          trial_start: string | null
          updated_at: string
          user_id: string
        }
        Insert: {
          cancel_at_period_end?: boolean
          created_at?: string
          current_period_end?: string | null
          current_period_start?: string | null
          id?: string
          status: string
          stripe_customer_id: string
          stripe_subscription_id: string
          subscription_product_id?: string | null
          trial_end?: string | null
          trial_start?: string | null
          updated_at?: string
          user_id: string
        }
        Update: {
          cancel_at_period_end?: boolean
          created_at?: string
          current_period_end?: string | null
          current_period_start?: string | null
          id?: string
          status?: string
          stripe_customer_id?: string
          stripe_subscription_id?: string
          subscription_product_id?: string | null
          trial_end?: string | null
          trial_start?: string | null
          updated_at?: string
          user_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "user_subscriptions_subscription_product_id_fkey"
            columns: ["subscription_product_id"]
            isOneToOne: false
            referencedRelation: "subscription_products"
            referencedColumns: ["id"]
          },
        ]
      }
      webhook_events: {
        Row: {
          attempts: number
          id: string
          last_error: string | null
          processed_at: string | null
          processing_started_at: string | null
          received_at: string
          status: string
          type: string
        }
        Insert: {
          attempts?: number
          id: string
          last_error?: string | null
          processed_at?: string | null
          processing_started_at?: string | null
          received_at?: string
          status?: string
          type: string
        }
        Update: {
          attempts?: number
          id?: string
          last_error?: string | null
          processed_at?: string | null
          processing_started_at?: string | null
          received_at?: string
          status?: string
          type?: string
        }
        Relationships: []
      }
    }
    Views: {
      [_ in never]: never
    }
    Functions: {
      admin_search_profiles: {
        Args: {
          p_limit?: number
          p_offset?: number
          p_search?: string
          p_status?: string
          p_subscription_status?: string
        }
        Returns: {
          birthdate: string
          created_at: string
          email: string
          gender: string
          has_pending_texts: boolean
          id: string
          moderation_status: string
          nickname: string
          primary_photo_key: string
          subscription_status: string
          total_count: number
        }[]
      }
      audit_details_are_minimal: { Args: { details: Json }; Returns: boolean }
      can_read_photo_object: {
        Args: { p_object_name: string }
        Returns: boolean
      }
      can_view_private_photos: {
        Args: { p_owner_profile_id: string; p_viewer_profile_id: string }
        Returns: boolean
      }
      claim_message_email_slot: {
        Args: {
          p_conversation_id: string
          p_cooldown_minutes: number
          p_recipient_profile_id: string
        }
        Returns: boolean
      }
      claim_webhook_event: {
        Args: { p_id: string; p_stale_seconds?: number; p_type: string }
        Returns: string
      }
      get_my_conversations: {
        Args: never
        Returns: {
          conversation_id: string
          last_message_at: string
          last_message_content: string
          last_message_sender_profile_id: string
          other_last_seen_at: string
          other_nickname: string
          other_photo_key: string
          other_profile_id: string
          message_count: number
          unread_count: number
        }[]
      }
      get_my_favorites: {
        Args: never
        Returns: {
          commune_nom: string
          favorited_at: string
          favorited_profile_id: string
          last_seen_at: string
          nickname: string
          photo_key: string
        }[]
      }
      get_my_ignored_profiles: {
        Args: never
        Returns: {
          ignored_at: string
          ignored_profile_id: string
          nickname: string
        }[]
      }
      get_my_photo_access: {
        Args: never
        Returns: {
          nickname: string
          photo_key: string
          status: string
          updated_at: string
          viewer_profile_id: string
        }[]
      }
      get_my_roles: { Args: never; Returns: string[] }
      get_profile_detail: {
        Args: { p_profile_id: string }
        Returns: {
          age: number
          bio: string
          body_type: string
          commune_insee_code: string
          commune_nom: string
          department_name: string
          drinker: string
          education_level: string
          employment_status: string
          ethnicity: string
          eye_color: string
          gender: string
          hair_color: string
          has_children: boolean
          height: number
          id: string
          income_range: string
          interests: string[]
          languages_spoken: string[]
          last_seen_at: string
          looking_for: string
          nickname: string
          occupation: string
          origin_country_codes: string[]
          origin_country_code: string
          photo_access_status: string
          photo_keys: string[]
          private_photo_count: number
          region_name: string
          relationship_goal: string
          religion: string
          religiosity_level: string
          smoker: string
          wants_children: string
          weight: number
        }[]
      }
      has_active_dating_subscription: {
        Args: { p_user_id: string }
        Returns: boolean
      }
      is_admin_or_moderator: { Args: { p_user_id: string }; Returns: boolean }
      is_profile_ignored: {
        Args: { p_ignored_profile_id: string; p_ignorer_profile_id: string }
        Returns: boolean
      }
      normalize_profile_language: {
        Args: { p_value: string }
        Returns: string
      }
      prune_webhook_events: {
        Args: { p_older_than_days: number }
        Returns: number
      }
      record_special_category_consent: {
        Args: { p_version: string }
        Returns: undefined
      }
      release_message_email_slot: {
        Args: { p_conversation_id: string; p_recipient_profile_id: string }
        Returns: undefined
      }
      request_photo_access: {
        Args: { p_owner_profile_id: string }
        Returns: undefined
      }
      review_profile_texts: {
        Args: {
          p_approve: boolean
          p_expected_version: number
          p_profile_id: string
        }
        Returns: {
          bio: string | null
          bio_pending: string | null
          birthdate: string
          body_type: string | null
          commune_insee_code: string | null
          created_at: string
          deleted_at: string | null
          drinker: string | null
          education_level: string | null
          email_new_message_cooldown_minutes: number
          email_new_message_notifications: boolean
          employment_status: string | null
          ethnicity: string | null
          eye_color: string | null
          gender: string
          hair_color: string | null
          has_children: boolean | null
          height: number | null
          id: string
          income_range: string | null
          interests: string[]
          languages_spoken: string[]
          last_seen_at: string | null
          looking_for: string | null
          looking_for_pending: string | null
          moderated_at: string | null
          moderated_by: string | null
          moderation_notes: string | null
          moderation_status: string
          nickname: string
          occupation: string | null
          origin_country_codes: string[]
          origin_country_code: string | null
          relationship_goal: string | null
          religion: string | null
          religiosity_level: string | null
          show_online_status: boolean
          smoker: string | null
          special_category_consent: boolean
          special_category_consent_at: string | null
          special_category_consent_version: string | null
          text_review_version: number
          updated_at: string
          user_id: string
          wants_children: string | null
          weight: number | null
        }
        SetofOptions: {
          from: "*"
          to: "profiles"
          isOneToOne: true
          isSetofReturn: false
        }
      }
      search_profiles: {
        Args: {
          p_commune_insee_code?: string
          p_department_code?: string
          p_gender?: string
          p_limit?: number
          p_max_age?: number
          p_min_age?: number
          p_offset?: number
          p_origin_country_codes?: string[]
          p_languages_spoken?: string[]
          p_origin_country_code?: string
          p_region_code?: string
          p_relationship_goal?: string
        }
        Returns: {
          age: number
          commune_insee_code: string
          commune_nom: string
          gender: string
          id: string
          nickname: string
          primary_photo_key: string
          origin_country_codes: string[]
          relationship_goal: string
          religion: string
        }[]
      }
      send_message_command: {
        Args: {
          p_content: string
          p_recipient_profile_id: string
          p_sender_user_id: string
        }
        Returns: {
          content: string
          conversation_id: string
          created_at: string
          id: string
          is_read: boolean
          recipient_profile_id: string
          sender_profile_id: string
          updated_at: string
        }
        SetofOptions: {
          from: "*"
          to: "messages"
          isOneToOne: true
          isSetofReturn: false
        }
      }
      set_photo_access: {
        Args: { p_grant: boolean; p_viewer_profile_id: string }
        Returns: undefined
      }
      show_limit: { Args: never; Returns: number }
      show_trgm: { Args: { "": string }; Returns: string[] }
      submit_profile_texts: {
        Args: { p_bio: string; p_looking_for: string }
        Returns: undefined
      }
    }
    Enums: {
      [_ in never]: never
    }
    CompositeTypes: {
      [_ in never]: never
    }
  }
}

type DatabaseWithoutInternals = Omit<Database, "__InternalSupabase">

type DefaultSchema = DatabaseWithoutInternals[Extract<keyof Database, "public">]

export type Tables<
  DefaultSchemaTableNameOrOptions extends
    | keyof (DefaultSchema["Tables"] & DefaultSchema["Views"])
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends (DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof (DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"] &
        DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Views"])
    : never) = never,
> = DefaultSchemaTableNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? (DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"] &
      DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Views"])[TableName] extends {
      Row: infer R
    }
    ? R
    : never
  : DefaultSchemaTableNameOrOptions extends keyof (DefaultSchema["Tables"] &
        DefaultSchema["Views"])
    ? (DefaultSchema["Tables"] &
        DefaultSchema["Views"])[DefaultSchemaTableNameOrOptions] extends {
        Row: infer R
      }
      ? R
      : never
    : never

export type TablesInsert<
  DefaultSchemaTableNameOrOptions extends
    | keyof DefaultSchema["Tables"]
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends (DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"]
    : never) = never,
> = DefaultSchemaTableNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"][TableName] extends {
      Insert: infer I
    }
    ? I
    : never
  : DefaultSchemaTableNameOrOptions extends keyof DefaultSchema["Tables"]
    ? DefaultSchema["Tables"][DefaultSchemaTableNameOrOptions] extends {
        Insert: infer I
      }
      ? I
      : never
    : never

export type TablesUpdate<
  DefaultSchemaTableNameOrOptions extends
    | keyof DefaultSchema["Tables"]
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends (DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"]
    : never) = never,
> = DefaultSchemaTableNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"][TableName] extends {
      Update: infer U
    }
    ? U
    : never
  : DefaultSchemaTableNameOrOptions extends keyof DefaultSchema["Tables"]
    ? DefaultSchema["Tables"][DefaultSchemaTableNameOrOptions] extends {
        Update: infer U
      }
      ? U
      : never
    : never

export type Enums<
  DefaultSchemaEnumNameOrOptions extends
    | keyof DefaultSchema["Enums"]
    | { schema: keyof DatabaseWithoutInternals },
  EnumName extends (DefaultSchemaEnumNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaEnumNameOrOptions["schema"]]["Enums"]
    : never) = never,
> = DefaultSchemaEnumNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[DefaultSchemaEnumNameOrOptions["schema"]]["Enums"][EnumName]
  : DefaultSchemaEnumNameOrOptions extends keyof DefaultSchema["Enums"]
    ? DefaultSchema["Enums"][DefaultSchemaEnumNameOrOptions]
    : never

export type CompositeTypes<
  PublicCompositeTypeNameOrOptions extends
    | keyof DefaultSchema["CompositeTypes"]
    | { schema: keyof DatabaseWithoutInternals },
  CompositeTypeName extends (PublicCompositeTypeNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[PublicCompositeTypeNameOrOptions["schema"]]["CompositeTypes"]
    : never) = never,
> = PublicCompositeTypeNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[PublicCompositeTypeNameOrOptions["schema"]]["CompositeTypes"][CompositeTypeName]
  : PublicCompositeTypeNameOrOptions extends keyof DefaultSchema["CompositeTypes"]
    ? DefaultSchema["CompositeTypes"][PublicCompositeTypeNameOrOptions]
    : never

export const Constants = {
  graphql_public: {
    Enums: {},
  },
  public: {
    Enums: {},
  },
} as const
