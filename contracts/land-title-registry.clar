;; NFT Land Ownership Titles Registry
;; A comprehensive system for digitizing and managing land ownership as NFTs

;; Define NFT trait for land titles
(define-non-fungible-token land-title uint)

;; Error codes for better debugging
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_NOT_OWNER (err u101))
(define-constant ERR_TITLE_NOT_FOUND (err u102))
(define-constant ERR_ALREADY_EXISTS (err u103))
(define-constant ERR_INVALID_COORDINATES (err u104))
(define-constant ERR_INVALID_DIMENSIONS (err u105))
(define-constant ERR_CONTRACT_PAUSED (err u106))
(define-constant ERR_NOT_VERIFIED (err u107))
(define-constant ERR_INSUFFICIENT_PAYMENT (err u108))
(define-constant ERR_VERIFIER_NOT_AUTHORIZED (err u109))
(define-constant ERR_TITLE_ALREADY_VERIFIED (err u110))

;; Contract owner and configuration
(define-constant CONTRACT_OWNER tx-sender)
(define-constant REGISTRATION_FEE u1000000) ;; 1 STX in microSTX

;; Contract state variables
(define-data-var contract-paused bool false)
(define-data-var next-token-id uint u1)
(define-data-var total-registered uint u0)
(define-data-var total-fees-collected uint u0)

;; Data structures for land title information
(define-map land-titles uint {
    owner: principal,
    latitude: int,
    longitude: int,
    plot-length: uint,
    plot-width: uint,
    area-sqm: uint,
    legal-id: (string-ascii 50),
    location-description: (string-utf8 200),
    registration-timestamp: uint,
    last-updated: uint,
    contact-info: (string-utf8 100),
    property-type: (string-ascii 20),
    is-verified: bool,
    verification-timestamp: (optional uint),
    verifier-authority: (optional principal),
    verification-notes: (optional (string-utf8 200))
})

;; Track ownership history for each land title
(define-map ownership-history uint (list 20 {
    previous-owner: principal,
    new-owner: principal,
    transfer-timestamp: uint,
    transfer-reason: (string-utf8 100),
    transaction-id: (optional (buff 32))
}))

;; Verification authority management
(define-map authorized-verifiers principal bool)

;; Reverse mapping for quick owner lookups
(define-map owner-titles principal (list 100 uint))

;; Land coordinate validation ranges
(define-constant MIN_LATITUDE -90000000) ;; -90 degrees * 1e6 for precision
(define-constant MAX_LATITUDE 90000000)  ;; 90 degrees * 1e6 for precision
(define-constant MIN_LONGITUDE -180000000) ;; -180 degrees * 1e6 for precision
(define-constant MAX_LONGITUDE 180000000)  ;; 180 degrees * 1e6 for precision

;; Plot dimension limits (in square meters)
(define-constant MIN_PLOT_DIMENSION u1)
(define-constant MAX_PLOT_DIMENSION u100000000) ;; 100,000 km for very large parcels

;; Administrative functions

;; Initialize contract and set up initial verifier
(define-public (initialize-contract)
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (map-set authorized-verifiers CONTRACT_OWNER true)
        (ok true)
    )
)

;; Add authorized verifier (only contract owner)
(define-public (add-verifier (verifier principal))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (not (var-get contract-paused)) ERR_CONTRACT_PAUSED)
        (map-set authorized-verifiers verifier true)
        (ok true)
    )
)

;; Remove authorized verifier (only contract owner)
(define-public (remove-verifier (verifier principal))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (not (var-get contract-paused)) ERR_CONTRACT_PAUSED)
        (map-delete authorized-verifiers verifier)
        (ok true)
    )
)

;; Toggle contract pause state (emergency function)
(define-public (toggle-pause)
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (var-set contract-paused (not (var-get contract-paused)))
        (ok (var-get contract-paused))
    )
)

;; Core land title functions

;; Register a new land title
(define-public (register-land-title 
    (latitude int) 
    (longitude int) 
    (plot-length uint) 
    (plot-width uint) 
    (legal-id (string-ascii 50)) 
    (location-description (string-utf8 200))
    (contact-info (string-utf8 100))
    (property-type (string-ascii 20)))
    (let (
        (token-id (var-get next-token-id))
        (area-sqm (* plot-length plot-width))
        (current-timestamp (unwrap! (get-stacks-block-info? time (- stacks-block-height u1)) ERR_TITLE_NOT_FOUND))
    )
        ;; Validation checks
        (asserts! (not (var-get contract-paused)) ERR_CONTRACT_PAUSED)
        (asserts! (and (>= latitude MIN_LATITUDE) (<= latitude MAX_LATITUDE)) ERR_INVALID_COORDINATES)
        (asserts! (and (>= longitude MIN_LONGITUDE) (<= longitude MAX_LONGITUDE)) ERR_INVALID_COORDINATES)
        (asserts! (and (>= plot-length MIN_PLOT_DIMENSION) (<= plot-length MAX_PLOT_DIMENSION)) ERR_INVALID_DIMENSIONS)
        (asserts! (and (>= plot-width MIN_PLOT_DIMENSION) (<= plot-width MAX_PLOT_DIMENSION)) ERR_INVALID_DIMENSIONS)
        
        ;; Payment verification
        (asserts! (>= (stx-get-balance tx-sender) REGISTRATION_FEE) ERR_INSUFFICIENT_PAYMENT)
        
        ;; Transfer registration fee
        (try! (stx-transfer? REGISTRATION_FEE tx-sender CONTRACT_OWNER))
        
        ;; Mint NFT to the registrant
        (try! (nft-mint? land-title token-id tx-sender))
        
        ;; Store land title data
        (map-set land-titles token-id {
            owner: tx-sender,
            latitude: latitude,
            longitude: longitude,
            plot-length: plot-length,
            plot-width: plot-width,
            area-sqm: area-sqm,
            legal-id: legal-id,
            location-description: location-description,
            registration-timestamp: current-timestamp,
            last-updated: current-timestamp,
            contact-info: contact-info,
            property-type: property-type,
            is-verified: false,
            verification-timestamp: none,
            verifier-authority: none,
            verification-notes: none
        })
        
        ;; Update owner's title list
        (map-set owner-titles tx-sender 
            (unwrap! (as-max-len? 
                (append (default-to (list) (map-get? owner-titles tx-sender)) token-id) 
                u100) 
            ERR_TITLE_NOT_FOUND))
        
        ;; Initialize ownership history
        (map-set ownership-history token-id (list {
            previous-owner: tx-sender,
            new-owner: tx-sender,
            transfer-timestamp: current-timestamp,
            transfer-reason: u"Initial Registration",
            transaction-id: none
        }))
        
        ;; Update contract state
        (var-set next-token-id (+ token-id u1))
        (var-set total-registered (+ (var-get total-registered) u1))
        (var-set total-fees-collected (+ (var-get total-fees-collected) REGISTRATION_FEE))
        
        (print {
            event: "land-title-registered",
            token-id: token-id,
            owner: tx-sender,
            coordinates: {latitude: latitude, longitude: longitude},
            area: area-sqm,
            legal-id: legal-id
        })
        
        (ok token-id)
    )
)

;; Transfer land title ownership
(define-public (transfer-title (token-id uint) (new-owner principal) (transfer-reason (string-utf8 100)))
    (let (
        (current-owner (unwrap! (nft-get-owner? land-title token-id) ERR_TITLE_NOT_FOUND))
        (land-data (unwrap! (map-get? land-titles token-id) ERR_TITLE_NOT_FOUND))
        (current-timestamp (unwrap! (get-stacks-block-info? time (- stacks-block-height u1)) ERR_TITLE_NOT_FOUND))
        (current-history (default-to (list) (map-get? ownership-history token-id)))
    )
        ;; Authorization and validation checks
        (asserts! (not (var-get contract-paused)) ERR_CONTRACT_PAUSED)
        (asserts! (is-eq tx-sender current-owner) ERR_NOT_OWNER)
        (asserts! (get is-verified land-data) ERR_NOT_VERIFIED)
        
        ;; Transfer the NFT
        (try! (nft-transfer? land-title token-id current-owner new-owner))
        
        ;; Update land title ownership
        (map-set land-titles token-id (merge land-data {
            owner: new-owner,
            last-updated: current-timestamp
        }))
        
        ;; Update ownership history
        (map-set ownership-history token-id 
            (unwrap! (as-max-len? 
                (append current-history {
                    previous-owner: current-owner,
                    new-owner: new-owner,
                    transfer-timestamp: current-timestamp,
                    transfer-reason: transfer-reason,
                    transaction-id: none
                })
                u20)
            ERR_TITLE_NOT_FOUND))
        
        ;; Update owner title lists
        (map-set owner-titles new-owner 
            (unwrap! (as-max-len? 
                (append (default-to (list) (map-get? owner-titles new-owner)) token-id) 
                u100) 
            ERR_TITLE_NOT_FOUND))
        
        (print {
            event: "land-title-transferred",
            token-id: token-id,
            from: current-owner,
            to: new-owner,
            reason: transfer-reason
        })
        
        (ok true)
    )
)

;; Update land title metadata (non-ownership data)
(define-public (update-metadata 
    (token-id uint) 
    (new-contact-info (string-utf8 100))
    (new-location-description (string-utf8 200)))
    (let (
        (current-owner (unwrap! (nft-get-owner? land-title token-id) ERR_TITLE_NOT_FOUND))
        (land-data (unwrap! (map-get? land-titles token-id) ERR_TITLE_NOT_FOUND))
        (current-timestamp (unwrap! (get-stacks-block-info? time (- stacks-block-height u1)) ERR_TITLE_NOT_FOUND))
    )
        ;; Authorization checks
        (asserts! (not (var-get contract-paused)) ERR_CONTRACT_PAUSED)
        (asserts! (is-eq tx-sender current-owner) ERR_NOT_OWNER)
        
        ;; Update metadata
        (map-set land-titles token-id (merge land-data {
            contact-info: new-contact-info,
            location-description: new-location-description,
            last-updated: current-timestamp
        }))
        
        (print {
            event: "land-title-metadata-updated",
            token-id: token-id,
            owner: tx-sender
        })
        
        (ok true)
    )
)

;; Verify a land title (only authorized verifiers)
(define-public (verify-title 
    (token-id uint) 
    (verification-notes (string-utf8 200)))
    (let (
        (land-data (unwrap! (map-get? land-titles token-id) ERR_TITLE_NOT_FOUND))
        (current-timestamp (unwrap! (get-stacks-block-info? time (- stacks-block-height u1)) ERR_TITLE_NOT_FOUND))
    )
        ;; Authorization checks
        (asserts! (not (var-get contract-paused)) ERR_CONTRACT_PAUSED)
        (asserts! (default-to false (map-get? authorized-verifiers tx-sender)) ERR_VERIFIER_NOT_AUTHORIZED)
        (asserts! (not (get is-verified land-data)) ERR_TITLE_ALREADY_VERIFIED)
        
        ;; Mark as verified
        (map-set land-titles token-id (merge land-data {
            is-verified: true,
            verification-timestamp: (some current-timestamp),
            verifier-authority: (some tx-sender),
            verification-notes: (some verification-notes),
            last-updated: current-timestamp
        }))
        
        (print {
            event: "land-title-verified",
            token-id: token-id,
            verifier: tx-sender,
            timestamp: current-timestamp
        })
        
        (ok true)
    )
)

;; Read-only functions for querying land title data

;; Get complete land title details
(define-read-only (get-land-details (token-id uint))
    (map-get? land-titles token-id)
)

;; Get current owner of a land title
(define-read-only (get-current-owner (token-id uint))
    (nft-get-owner? land-title token-id)
)

;; Get verification status and details
(define-read-only (get-verification-status (token-id uint))
    (match (map-get? land-titles token-id)
        land-data (ok {
            is-verified: (get is-verified land-data),
            verification-timestamp: (get verification-timestamp land-data),
            verifier-authority: (get verifier-authority land-data),
            verification-notes: (get verification-notes land-data)
        })
        ERR_TITLE_NOT_FOUND
    )
)

;; Get ownership history for a land title
(define-read-only (get-ownership-history (token-id uint))
    (map-get? ownership-history token-id)
)

;; Get all land titles owned by a principal
(define-read-only (get-titles-by-owner (owner principal))
    (map-get? owner-titles owner)
)

;; Get contract statistics
(define-read-only (get-contract-stats)
    (ok {
        total-registered: (var-get total-registered),
        next-token-id: (var-get next-token-id),
        total-fees-collected: (var-get total-fees-collected),
        registration-fee: REGISTRATION_FEE,
        is-paused: (var-get contract-paused)
    })
)

;; Check if a principal is an authorized verifier
(define-read-only (is-authorized-verifier (verifier principal))
    (default-to false (map-get? authorized-verifiers verifier))
)

;; Get geographic boundaries for a land title
(define-read-only (get-land-boundaries (token-id uint))
    (match (map-get? land-titles token-id)
        land-data (ok {
            center-lat: (get latitude land-data),
            center-lng: (get longitude land-data),
            plot-length: (get plot-length land-data),
            plot-width: (get plot-width land-data),
            total-area: (get area-sqm land-data)
        })
        ERR_TITLE_NOT_FOUND
    )
)

;; Search functionality for land titles in geographic area
(define-read-only (get-titles-in-area (min-lat int) (max-lat int) (min-lng int) (max-lng int))
    (ok "Geographic search functionality would require additional indexing")
)

;; Utility functions

;; Calculate distance between two coordinate points (simplified)
(define-private (calculate-distance (lat1 int) (lng1 int) (lat2 int) (lng2 int))
    (let (
        (lat-diff (if (> lat1 lat2) (- lat1 lat2) (- lat2 lat1)))
        (lng-diff (if (> lng1 lng2) (- lng1 lng2) (- lng2 lng1)))
    )
        (+ lat-diff lng-diff)
    )
)

;; Validate coordinate ranges
(define-private (is-valid-coordinate (latitude int) (longitude int))
    (and 
        (and (>= latitude MIN_LATITUDE) (<= latitude MAX_LATITUDE))
        (and (>= longitude MIN_LONGITUDE) (<= longitude MAX_LONGITUDE))
    )
)

;; Emergency functions

;; Withdraw accumulated fees (only contract owner)
(define-public (withdraw-fees (amount uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (<= amount (var-get total-fees-collected)) ERR_INSUFFICIENT_PAYMENT)
        (try! (as-contract (stx-transfer? amount tx-sender CONTRACT_OWNER)))
        (var-set total-fees-collected (- (var-get total-fees-collected) amount))
        (ok true)
    )
)

;; Get total token supply
(define-read-only (get-last-token-id)
    (ok (- (var-get next-token-id) u1))
)

;; Get token URI (for NFT standard compliance)
(define-read-only (get-token-uri (token-id uint))
    (ok (some "https://land-titles.api/metadata/"))
)

