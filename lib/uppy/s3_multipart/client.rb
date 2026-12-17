require "aws-sdk-s3"

module Uppy
  module S3Multipart
    class Client
      attr_reader :bucket

      def initialize(bucket:, presigned_host: nil)
        @bucket           = bucket
        @presigned_client = build_presigned_client(bucket.client, presigned_host) if presigned_host
      end

      def create_multipart_upload(key:, **)
        multipart_upload = object(key).initiate_multipart_upload(**)

        { upload_id: multipart_upload.id, key: multipart_upload.object_key }
      end

      def list_parts(upload_id:, key:, **)
        multipart_upload = multipart_upload(upload_id, key)
        multipart_parts  = multipart_upload.parts(**).to_a

        multipart_parts.map { |part| part.data.to_h.slice(:part_number, :size, :etag) }
      end

      def prepare_upload_part(upload_id:, key:, part_number:, **)
        presigned_url = presigner.presigned_url(:upload_part,
          bucket: bucket.name,
          key: object(key).key,
          upload_id:,
          part_number:,
          body: "",
          **,
        )

        { url: presigned_url }
      end

      def complete_multipart_upload(upload_id:, key:, parts:, **)
        multipart_upload = multipart_upload(upload_id, key)
        multipart_upload.complete(
          multipart_upload: { parts: },
          **
        )

        { location: object_url(key:) }
      end

      def object_url(key:, public: nil, **)
        if public
          object(key).public_url(**)
        else
          presigner.presigned_url(:get_object, bucket: bucket.name, key: object(key).key, **)
        end
      end

      def abort_multipart_upload(upload_id:, key:, **)
        multipart_upload = multipart_upload(upload_id, key)
        multipart_upload.abort(**)

        {}
      end

      private

      def multipart_upload(upload_id, key)
        object(key).multipart_upload(upload_id)
      end

      def object(key)
        bucket.object(key)
      end

      def presigner
        Aws::S3::Presigner.new(client: @presigned_client || client)
      end

      def build_presigned_client(client, host)
        endpoint      = client.config.endpoint.dup
        endpoint.host = host

        Aws::S3::Client.new(
          **%i[credentials region force_path_style].to_h { |name| [name, client.config.public_send(name)] },
          endpoint:,
        )
      end

      def client
        bucket.client
      end
    end
  end
end
